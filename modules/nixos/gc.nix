{ ... }:
{
  flake.modules.nixos.gc =
    { ... }:

    {
      # Optimize storage and automatic scheduled GC running
      # If you want to run GC manually, use commands:
      # `nix-store --optimize` for finding and eliminating redundant copies of identical store paths
      # `nix-store --gc` for optimizing the nix store and removing unreferenced and obsolete store paths
      # `nix-collect-garbage -d` for deleting old generations of user profiles
      # 注意：auto-optimise-store 已在 nixos/nix.nix 的 nix.settings 中统一设置，勿在此重复。
      nix.optimise.automatic = true;
      nix.gc = {
        automatic = true;
        dates = "weekly";
        options = "--delete-older-than 14d";
      };
    };
}
