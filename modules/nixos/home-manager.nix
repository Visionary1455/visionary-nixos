# 把 Home Manager 作为 NixOS 模块接入：用户环境随系统 rebuild 一起激活。
# 用户侧模块清单由 `flake.modules.homeManager.default` 汇总（modules/home/default.nix）。
{ self, inputs, ... }:
let
  identity = import ../../host/identity.nix;
in
{
  flake.modules.nixos.home-manager =
    { ... }:
    {
      imports = [ inputs.home-manager.nixosModules.home-manager ];

      home-manager = {
        verbose = true;
        useGlobalPkgs = true;
        useUserPackages = true;
        backupFileExtension = "backhm";
        extraSpecialArgs = {
          inherit inputs;
          identity = identity;
          # 保持为 path（相对本文件的 ../../dotfile）：各模块用
          # `dotfile_dir + /.config/...` 拼接，string + 绝对路径在 pure eval 下被禁止，
          # 而把 store path 字符串转回 path 同样被禁止。
          dotfile_dir = ../../dotfile;
        };
        users.${identity.username} = self.modules.homeManager.default;
      };
    };
}
