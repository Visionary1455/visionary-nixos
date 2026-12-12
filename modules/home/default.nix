# Home Manager 类模块的唯一启用清单。
# 每个文件通过 `flake.modules.homeManager.<name>` 暴露自己（见 modules/home/*.nix）。
{ self, ... }:
let
  identity = import ../../host/identity.nix;
in
{
  flake.modules.homeManager.default =
    { lib, ... }:
    {
      imports = with self.modules.homeManager; [
        mutable
        xdg
        qt

        sops
        bat
        chrome
        ddns-go
        deepseek-harness
        dolphin
        fastfetch
        frpc
        git
        neovim
        niri
        nix-skills
        noctalia
        obsidian
        opencode
        shell
        terminals
        tmux
        wayvnc
        yazi
      ];

      # 创建 Hypr 相关目录（供 home.file 的 logo 目录使用）
      home.activation.createHyprConfigs = lib.hm.dag.entryAfter [ "mutableGeneration" ] ''
        mkdir -p "$HOME/.config/fastfetch/logo"
      '';

      home = {
        username = identity.username;
        homeDirectory = "/home/${identity.username}";
        stateVersion = identity.stateVersion;
      };
    };
}
