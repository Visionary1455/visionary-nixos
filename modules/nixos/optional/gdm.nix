{ ... }:
{
  flake.modules.nixos.gdm =
    { ... }:

    {
      # Enable Display Manager
      services.displayManager.gdm.enable = true;
    };
}
