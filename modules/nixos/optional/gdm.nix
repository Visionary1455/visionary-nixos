{ ... }:
{
  flake.modules.nixos.gdm =
    { config, ... }:
    {
      # 默认启用的 SDDM 已占用 display-manager，两者同时启用会在激活时冲突。
      assertions = [
        {
          assertion = !config.services.displayManager.sddm.enable;
          message = "optional/gdm.nix：已启用 SDDM（默认），请先从 modules/nixos/default.nix 的启用清单移除 sddm，再启用 gdm。";
        }
      ];

      # Enable Display Manager
      services.displayManager.gdm.enable = true;
    };
}
