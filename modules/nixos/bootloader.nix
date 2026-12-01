{ ... }:
{
  flake.modules.nixos.bootloader =
    { pkgs, ... }:

    {
      # Bootloader.
      # 内核跟随 nixpkgs 的 `linuxPackages_latest`（当前 26.11 提供 7.3.x
      # 最新稳定内核）；旧实现用 nixpkgs-unstable 的 linuxPackages_7_1，
      # 现在稳定分支已足够新，不再需要为内核引入 unstable。
      boot.kernelPackages = pkgs.linuxPackages_latest;
      boot.loader.systemd-boot.enable = true;
      # 限制保留的启动条目数，防止 ESP 分区被旧内核/initrd 占满
      boot.loader.systemd-boot.configurationLimit = 8;
      boot.loader.efi.canTouchEfiVariables = true;
      boot.loader.timeout = 2;
      boot.initrd.enable = true;
      # 26.11 起脚本式 initrd 已移除，systemd-initrd 成为唯一实现，
      # `boot.initrd.systemd.enable` / `boot.initrd.verbose` 已无效果，勿再设置。
      # boot.initrd.availableKernelModules = [ "i915" ];
      # boot.initrd.kernelModules          = [ "i915" ];
      # boot.consoleLogLevel = 3;
      # boot.plymouth = {
      #   enable = true;
      #   font = "${pkgs.jetbrains-mono}/share/fonts/truetype/JetBrainsMono-Regular.ttf";
      #   themePackages = [ pkgs.catppuccin-plymouth ];
      #   theme = "catppuccin-macchiato";
      # };
    };
}
