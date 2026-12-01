# 自定义包（packages/）的 flake 输出，两者都从 packages/default.nix 派生：
#   flake.overlays.default           —— 在 modules/nixos/default.nix 里通过
#                                       nixpkgs.overlays 挂载，模块内直接用 pkgs.<name>
#   flake.packages.<system>.<name>   —— 便于 `nix build .#sddm-candy` 单独调试
{ inputs, ... }:
let
  identity = import ../../host/identity.nix;
  pkgs = inputs.nixpkgs.legacyPackages.${identity.system};
in
{
  flake.overlays.default = final: _prev: import ../../packages { callPackage = final.callPackage; };

  flake.packages.${identity.system} = import ../../packages { callPackage = pkgs.callPackage; };
}
