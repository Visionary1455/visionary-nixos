# NixOS 类模块的唯一启用清单。
# 每个文件通过 `flake.modules.nixos.<name>` 暴露自己（见 modules/nixos/*.nix）。
# 普通模块直接列在下方 imports；可选模块（modules/nixos/optional/）不在这里，
# 而是由 `flake.lib.mkNixosModules` 的函数参数开关，见文件末尾。
{
  self,
  inputs,
  ...
}:
let
  identity = import ../../host/identity.nix;
in
{
  flake.modules.nixos.default =
    { pkgs, ... }:
    {
      imports = with self.modules.nixos; [
        configuration
        hardware-configuration
        home-manager

        bootloader
        auto-upgrade
        gc
        fonts
        nix
        journald

        networking
        open-ssh
        opengl
        audio
        bluetooth
        fcitx5
        gaming
        hardware

        sddm

        shell
        lsp
        # C/C++ 工具链已移到 devShell：`nix develop`（见 modules/devshells/cpp.nix）
        niri

        clash-verge
        deepseek-harness
      ];

      # 本地包定义统一来自 flake.overlays.default（packages/ 目录），
      # 之后各模块直接用 pkgs.sddm-candy / pkgs.frpc-web 等即可。
      nixpkgs.overlays = [ self.overlays.default ];

      environment.systemPackages = with pkgs; [
        # 基础工具
        # 编辑器统一使用 neovim（nvim 命令由 home-manager 的 programs.neovim 提供），
        # 经典 vim 已移除，不提供 vim/vi 兼容命令。
        # 但 xxd 本是 vim 包的 propagated output，直接删掉 vim 会连带让它从系统 PATH 消失，
        # 因此显式保留 vim 的独立 xxd 输出——它只是十六进制查看/转换工具，与 vim 本身无关。
        vim.xxd
        wget
        curl
        unzip
        lshw
        grc
        btop

        # Wayland / 桌面
        wl-clipboard
        swaynotificationcenter
        libnotify
        cliphist
        feh

        # 多媒体
        # VLC 3.x 是 Qt5/X11 应用，在 niri 下经 xwayland-satellite 运行；
        # AMD 核显的 VA-API 硬解由 modules/nixos/opengl.nix 的 hardware.graphics 提供。
        vlc
        # 网易云音乐 GTK 客户端（第三方 Rust/GTK 实现，非官方 Electron 版）
        netease-cloud-music-gtk

        # 输入法相关网络工具
        networkmanager

        # 编辑器
        # 直接使用 nixpkgs 自带的 VSCode 下载地址。这里曾硬编码微软 CDN 的
        # vscodeCdnUrl 绕过被墙的 update.code.visualstudio.com，但该 URL 含
        # 版本相关的 commit/build 号：VSCode 每次升级（自动升级每周更新 nixpkgs）
        # 都会变成 hash mismatch，维护成本高。该域名目前已可直连，故移除覆盖。
        # 若再次不可达：`curl -I https://update.code.visualstudio.com/<版本>/linux-x64/stable`
        # 取到 CDN 重定向地址后，再按需覆盖 fetchurl。
        (vscode.override {
          commandLineArgs = [
            "--enable-wayland-ime"
            "--ozone-platform-hint=wayland"
          ];
        })

        # AI 助手：opencode 2（V2，numtide/llm-agents.nix，命令名为 opencode2；
        # nixpkgs 的 opencode 仍停留在 1.x）
        inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.opencode2
      ];

      # 开启用户的 linger，使 home-manager 的用户级服务
      # （如 modules/home/ddns-go.nix 中的 ddns-go）在开机后无需登录即可自启
      users.users.${identity.username}.linger = true;
    };

  # 可选模块（modules/nixos/optional/ 下的 6 个）的统一开关。
  # 只能通过函数参数启用，不再往 imports 清单里加名字：
  #   modules = self.lib.mkNixosModules { optional = [ "dms" "nvidia" ]; };
  # 不传参（或 optional = [ ]）即全部关闭。
  flake.lib.mkNixosModules =
    {
      optional ? [ ],
    }:
    [ self.modules.nixos.default ]
    ++ map (
      name:
      self.modules.nixos.${name}
        or (throw "mkNixosModules: 未知的可选模块 '${name}'（可选项见 modules/nixos/optional/）")
    ) optional;
}
