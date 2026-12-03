{ ... }:
{
  flake.modules.homeManager.tmux =
    { config, pkgs, ... }:

    let
      # 开机服务与 SSH 自动 attach 共用同一个会话名
      sessionName = "main";

      # 状态栏右段：CPU / MEM / VPN。
      # 输出直接带 tmux 样式序列（#[fg=...]），由 status-right 的 #(...) 插入。
      # PROXY/TUN 只在内部用于推导 VPN 状态：
      # - PROXY：读取 Clash Verge 的 enable_system_proxy 开关（verge.yaml），
      #   不再用 7897 端口/核心进程判断
      # - TUN：Clash Verge 的 TUN 接口存在（设备名默认 Mihomo）
      # VPN：系统代理或 TUN 任一启用即视为启用。
      statusRight = pkgs.writeShellScriptBin "tmux-status-right" ''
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

        # Clash 系统代理：读取 GUI 写入的 verge.yaml 开关
        # （只看开关，不再用 7897 端口/核心进程推断）
        data_home="$XDG_DATA_HOME"
        [ -n "$data_home" ] || data_home="$HOME/.local/share"
        verge_cfg="$data_home/io.github.clash-verge-rev.clash-verge-rev/verge.yaml"
        if [ -r "$verge_cfg" ] \
          && ${pkgs.gnugrep}/bin/grep -qE '^enable_system_proxy:[[:space:]]*true' "$verge_cfg"; then
          proxy_on=1
        else
          proxy_on=0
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
          # 关闭窗口后重排编号，避免编号跳空
          set -g renumber-windows on
          # 与系统剪贴板互通（kitty 支持 OSC 52）
          set -g set-clipboard on

          # ==== 状态栏：Catppuccin Mocha（与 kitty 主题一致），替代默认绿条 ====
          set -g status-interval 5
          set -g status-position bottom
          set -g status-justify left
          set -g status-style "bg=#181825,fg=#cdd6f4"
          set -g status-left-length 32
          set -g status-right-length 80

          # 左侧：会话名（蓝底深字），尾部用颜色块收边
          set -g status-left "#[bg=#87b0f9,fg=#11111b,bold] #{session_name} #[bg=#181825,fg=#87b0f9]▎#[default] "

          # 窗口列表：当前窗口用浅色块 + 蓝字强调
          set -g window-status-separator ""
          set -g window-status-format "#[fg=#6c7086] #I #[fg=#cdd6f4]#W #[default]"
          set -g window-status-current-format "#[bg=#313244,fg=#87b0f9,bold] #I #W #[bg=#181825,fg=#87b0f9]▎#[default]"
          set -g window-status-activity-style "fg=#f9e2af,bold"
          set -g window-status-bell-style "bg=#f38ba8,fg=#11111b,bold"

          # 右侧：CPU │ MEM │ Clash VPN（不显示主机名/用户名/日期/时间）
          set -g status-right " #(${statusRight}/bin/tmux-status-right) #[default]"

          # 面板边框、消息与复制模式配色
          set -g pane-border-style "fg=#313244"
          set -g pane-active-border-style "fg=#87b0f9"
          set -g message-style "bg=#313244,fg=#cdd6f4"
          set -g message-command-style "bg=#313244,fg=#87b0f9"
          set -g mode-style "bg=#87b0f9,fg=#11111b"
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
