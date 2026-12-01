# 主机入口：仓库里唯一的 nixosConfiguration。
# 启用的模块清单不在这里，而由 `flake.modules.nixos.default` 汇总
# （modules/nixos/default.nix），新增主机时只需再挂一个同名模块。
{ self, inputs, ... }:
let
  identity = import ../../host/identity.nix;
in
{
  flake.nixosConfigurations.${identity.hostname} = inputs.nixpkgs.lib.nixosSystem {
    system = identity.system;
    # 可选模块按函数参数启用，例如 { optional = [ "dms" ]; }；
    # 不传即全部关闭（可选项见 modules/nixos/optional/）。
    modules = self.lib.mkNixosModules { optional = [ ]; };
  };
}
