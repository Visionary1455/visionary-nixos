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

  # 微软官方 CDN 下载地址，用于绕过被墙的 update.code.visualstudio.com
  # 注意：VSCode 升级时需同步更新该 URL（commit 与 build 号会变），hash 由 nixpkgs 记录
  vscodeCdnUrl = "https://vscode.download.prss.microsoft.com/dbazure/download/stable/8b640eef5a6c6089c029249d48efa5c99adf7d51/code-stable-x64-1778006615.tar.gz";
in
{
  flake.modules.nixos.default =
    { pkgs, lib, ... }:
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
      ];

      # 本地包派生统一来自 flake.overlays.default（overlays/*.nix），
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

        # 输入法相关网络工具
        networkmanager

        # 编辑器
        (vscode.override {
          commandLineArgs = [
            "--enable-wayland-ime"
            "--ozone-platform-hint=wayland"
          ];
          # 仅替换主程序下载地址；vscode-server（commit: 前缀）保持原样
          fetchurl =
            args:
            pkgs.fetchurl (
              args
              // lib.optionalAttrs (
                lib.hasPrefix "https://update.code.visualstudio.com/" args.url
                && !lib.hasPrefix "https://update.code.visualstudio.com/commit:" args.url
              ) { url = vscodeCdnUrl; }
            );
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
