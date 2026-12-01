# flake 的 checks / formatter 输出。
# 本文件同时是“flake 类”的模块：它不产生 nixos/homeManager 模块，只配置 flake 输出。
{ self, inputs, ... }:
let
  identity = import ../../host/identity.nix;
in
{
  # `nix flake check` 会求值（并可构建）该检查，等价于构建完整系统闭包，
  # 因此本地快速校验请用 `nix flake check --no-build`。
  flake.checks.${identity.system}.default =
    self.nixosConfigurations.${identity.hostname}.config.system.build.toplevel;

  # nixfmt-tree 包装 nixfmt 并递归处理目录，避免 `nix fmt .` 的
  # "Passing directories is deprecated" 警告。
  flake.formatter.${identity.system} = inputs.nixpkgs.legacyPackages.${identity.system}.nixfmt-tree;
}
