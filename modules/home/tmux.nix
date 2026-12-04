{ ... }:
{
  flake.modules.homeManager.tmux =
    {
      config,
      lib,
      pkgs,
      ...
    }:

    let
      # 开机服务与 SSH 自动 attach 共用同一个会话名
      sessionName = "main";

      # 状态栏圆角分隔符：Powerline 的 U+E0B4（右半圆）。
      # 私有区字符容易被编辑工具吞掉，这里用 JSON 的 \u 转义生成。
      arrow = builtins.fromJSON "\"\\uE0B4\"";

      # 读取 GNOME 系统代理实际状态；schema 随脚本打包，不依赖系统是否装了 GNOME schema。
      gsettings = "${pkgs.glib.bin}/bin/gsettings";
      gsettingsSchemas = "${pkgs.gsettings-desktop-schemas}/share/gsettings-schemas/${pkgs.gsettings-desktop-schemas.name}/glib-2.0/schemas";

      # 状态栏右段：CPU / MEM / VPN。
      # 输出直接带 tmux 样式序列（#[fg=...]），由 status-right 的 #(...) 插入。
      # PROXY/TUN 只在内部用于推导 VPN 状态：
      # - PROXY：优先读 GNOME gsettings 的实际系统代理状态（clashctl 直接写
      #   gsettings，不会更新 verge.yaml 的 enable_system_proxy）；gsettings
      #   不可用时再回退到 verge.yaml 的开关
      # - TUN：Clash Verge 的 TUN 接口存在（设备名默认 Mihomo）
      # VPN：系统代理或 TUN 任一启用即视为启用。
      statusRight = pkgs.writeShellScriptBin "tmux-status-right" ''
        export GSETTINGS_SCHEMA_DIR="${gsettingsSchemas}"

        # CPU：/proc/stat 两次采样（间隔 0.2s），避免单次快照只能算出开机以来的均值
        read -r _ u n s i w irq sirq st _ < /proc/stat
        t1=$((u + n + s + i + w + irq + sirq + st))
        i1=$((i + w))
        ${pkgs.coreutils}/bin/sleep 0.2
        read -r _ u n s i w irq sirq st _ < /proc/stat
        t2=$((u + n + s + i + w + irq + sirq + st))
        i2=$((i + w))
        dt=$((t2 - t1))
        di=$((i2 - i1))
        if [ "$dt" -gt 0 ]; then
          cpu=$(( (dt - di) * 100 / dt ))
        else
          cpu=0
        fi

        # 内存：MemTotal 与 MemAvailable（更接近实际可用内存）
        mem=$(${pkgs.gawk}/bin/awk '/^MemTotal:/{t=$2} /^MemAvailable:/{a=$2} END{ if (t > 0) printf "%d", (t - a) * 100 / t; else print 0 }' /proc/meminfo)

        # Clash 系统代理：优先读 gsettings 的实际状态。
        # 只看 verge.yaml 的 enable_system_proxy 会把 clashctl 开启的系统代理误报为关闭。
        data_home="$XDG_DATA_HOME"
        [ -n "$data_home" ] || data_home="$HOME/.local/share"
        verge_cfg="$data_home/io.github.clash-verge-rev.clash-verge-rev/verge.yaml"

        proxy_port=$(${pkgs.gnused}/bin/sed -n 's/^verge_mixed_port:[[:space:]]*//p' "$verge_cfg" 2>/dev/null | ${pkgs.coreutils}/bin/head -n1)
        [ -n "$proxy_port" ] || proxy_port=7897

        proxy_on=0
        gs_mode=""
        # 没有 dconf GIO 模块时 gsettings 会退回内存后端并返回默认值，不能当作真实状态。
        case "''${GIO_EXTRA_MODULES:-}" in
          *dconf*)
            gs_mode=$(${gsettings} get org.gnome.system.proxy mode 2>/dev/null | ${pkgs.coreutils}/bin/tr -d "'")
            ;;
        esac
        if [ -n "$gs_mode" ]; then
          gs_host=$(${gsettings} get org.gnome.system.proxy.http host 2>/dev/null | ${pkgs.coreutils}/bin/tr -d "'")
          gs_port=$(${gsettings} get org.gnome.system.proxy.http port 2>/dev/null)
          if [ "$gs_mode" = "manual" ] \
            && [ "$gs_host" = "127.0.0.1" ] \
            && [ "$gs_port" = "$proxy_port" ]; then
            proxy_on=1
          fi
        elif [ -r "$verge_cfg" ] \
          && ${pkgs.gnugrep}/bin/grep -qE '^enable_system_proxy:[[:space:]]*true' "$verge_cfg"; then
          proxy_on=1
        fi

        # Clash TUN 模式：TUN 接口存在（Mihomo/Meta/utun/tunN/clashN）
        if ${pkgs.iproute2}/bin/ip -o link show 2>/dev/null \
          | ${pkgs.gnugrep}/bin/grep -qiE '^[0-9]+: (Mihomo|Meta|utun|tun[0-9]+|clash[0-9]*):'; then
          tun_enabled=1
        else
          tun_enabled=0
        fi

        # 系统代理或 TUN 任一启用，即认为 VPN 启用
        if [ "$proxy_on" -eq 1 ] || [ "$tun_enabled" -eq 1 ]; then
          vpn_state="ON"
          vpn_color="#a6e3a1"
        else
          vpn_state="OFF"
          vpn_color="#f38ba8"
        fi

        cpu_color="#a6e3a1"
        [ "$cpu" -ge 70 ] && cpu_color="#f9e2af"
        [ "$cpu" -ge 90 ] && cpu_color="#f38ba8"
        mem_color="#a6e3a1"
        [ "$mem" -ge 70 ] && mem_color="#f9e2af"
        [ "$mem" -ge 90 ] && mem_color="#f38ba8"

        printf '#[fg=#6c7086]CPU #[fg=%s]%s%% #[fg=#43465a]│ #[fg=#6c7086]MEM #[fg=%s]%s%% #[fg=#43465a]│ #[fg=#6c7086]VPN #[fg=%s]%s' \
          "$cpu_color" "$cpu" "$mem_color" "$mem" "$vpn_color" "$vpn_state"
      '';
    in
    {
      # 状态栏脚本必须进 home.packages：tmux.conf 里只是以字符串引用它，
      # 不加入包列表的话 Nix 不会把它构建进系统闭包，运行时 #() 会找不到文件。
      home.packages = [ statusRight ];

      # tmux 只作为「会话宿主」引入：不接管 kitty，也不替换 fish，
      # 终端模拟器仍是 kitty，tmux 内部的 shell 仍是 fish。
      programs.tmux = {
        enable = true;
        # 开机自启的 tmux server 由 systemd 拉起，其环境里没有登录 shell 信息，
        # 显式指定 default-shell 才能保证面板里跑的是 fish。
        shell = "${pkgs.fish}/bin/fish";
        # tmux-256color 的 terminfo 由 ncurses 提供（/run/current-system/sw/share/terminfo），
        # 比默认 screen-256color 更贴合现代终端。
        terminal = "tmux-256color";
        historyLimit = 50000;
        baseIndex = 1;
        mouse = true;
        keyMode = "vi";
        clock24 = true;
        focusEvents = true;
        # 降低 ESC 延迟，vim/nvim 按键响应更跟手
        escapeTime = 0;
        extraConfig = ''
          # kitty 支持真彩色与下划线，透传给 tmux 面板内的程序
          set -as terminal-features ",xterm-kitty:RGB:usstyle"
          # 真彩色：外层终端（SSH 下通常是 xterm-256color）的 terminfo 往往不带 RGB，
          # 显式告知 tmux；linux 虚拟控制台不支持，单独禁用。
          set -as terminal-features ",*:RGB"
          set -as terminal-features ",linux*:RGB@"
          # 与上面的 *:RGB 等价，保留这条以覆盖显式声明为 xterm-256color 的远端终端
          set -ag terminal-overrides ",xterm-256color:RGB"
          # 关闭窗口后重排编号，避免编号跳空
          set -g renumber-windows on
          # 与系统剪贴板互通（kitty 支持 OSC 52）
          set -g set-clipboard on

          # ==== 配色变量（Catppuccin Mocha）====
          # %hidden 是配置文件专用指令（不是 tmux 命令，需 tmux >= 3.5）：值写入
          # tmux 全局环境，但不传给面板里启动的进程。下面的 #{BG} 在绘制时读取。
          %hidden BG="#1e1e2e"
          %hidden FG="#cdd6f4"
          # 三段主色：深 → 中 → 亮
          %hidden C1="#313244"
          %hidden C2="#89b4fa"
          %hidden C3="#cba6f7"
          %hidden DARK="#1e1e2e"

          # ==== 状态栏：Catppuccin Mocha 连续色带 + powerline 箭头 ====
          set -g status on
          set -g status-position bottom
          set -g status-interval 5
          set -g status-justify left
          # 基底用 C1：窗口列表和段间空隙都铺满，整条栏不再露出 BG
          set -g status-style "bg=#{C1},fg=#{FG}"
          set -g status-left-length 70
          # 右侧只有 CPU/MEM/VPN 监控段，80 足够
          set -g status-right-length 80

          # 左侧：会话名（C1）→ 当前目录（C2）→ git 分支（C3）
          # 段与段之间用 powerline 圆角分隔符（U+E0B4）：
          # 它的 fg 是上一段底色、bg 是下一段底色，形成圆角过渡。
          set -g status-left "#[bg=#{C1},fg=#{FG},bold] #S #[fg=#{C1},bg=#{C2}]${arrow}#[bg=#{C2},fg=#{DARK}] #{=/-36/…:pane_current_path} #[fg=#{C2},bg=#{C3}]${arrow}#[bg=#{C3},fg=#{DARK}] ⑂ main #[fg=#{C3},bg=#{C1}]${arrow}"

          # 右侧：先从 C1 过渡回 BG，再显示 CPU │ MEM │ VPN
          set -g status-right "#[fg=#{C1},bg=#{BG}]${arrow} #(${statusRight}/bin/tmux-status-right) "

          # 窗口列表：整段铺 C1，当前窗口保持亮紫，并用圆角收尾
          set -g window-status-separator ""
          setw -g window-status-style "bg=#{C1},fg=#a6adc8"
          setw -g window-status-format "#[bg=#{C1},fg=#a6adc8] #I:#W "
          setw -g window-status-current-style "bg=#{C3},fg=#{DARK},bold"
          setw -g window-status-current-format "#[bg=#{C3},fg=#{DARK},bold] #I:#W #[fg=#{C3},bg=#{C1}]${arrow}"
          set -g window-status-activity-style "fg=#f9e2af,bold"
          set -g window-status-bell-style "bg=#f38ba8,fg=#{DARK},bold"

          # 面板边框、消息与复制模式配色
          set -g pane-border-style "fg=#{C1}"
          set -g pane-active-border-style "fg=#{C3}"
          set -g message-style "bg=#{C2},fg=#{DARK}"
          set -g message-command-style "bg=#{C3},fg=#{DARK}"
          set -g mode-style "bg=#{C2},fg=#{DARK}"
        '';
      };

      # 开机即拉起一个分离的 main 会话（用户级 linger 已在 system/default.nix 开启，
      # 无需图形登录）；会话已存在时保持原样，不会踢掉已 attach 的客户端。
      systemd.user.services.tmux-main = {
        Unit = {
          Description = "tmux detached session (${sessionName})";
          Documentation = [ "man:tmux(1)" ];
        };
        Service = {
          Type = "oneshot";
          RemainAfterExit = true;
          WorkingDirectory = "%h";
          ExecStart = "${pkgs.bash}/bin/bash -c '${pkgs.tmux}/bin/tmux has-session -t ${sessionName} 2>/dev/null || exec ${pkgs.tmux}/bin/tmux new-session -d -s ${sessionName}'";
        };
        Install.WantedBy = [ "default.target" ];
      };
    };
}
