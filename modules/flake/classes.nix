# Dendritic 模式的“模块类”声明。
# 每个 .nix 文件都是 flake-parts 模块，通过把模块挂到某个 class 下来声明它属于哪一类：
#   flake.modules.nixos.<name>        → NixOS 模块
#   flake.modules.homeManager.<name>  → Home Manager 模块
# 同一个文件也可以同时提供多个 class 的模块（Dendritic 的核心能力）。
{ lib, ... }:
{
  options.flake.lib = lib.mkOption {
    type = lib.types.lazyAttrsOf lib.types.raw;
    default = { };
    description = "flake 内部共享的辅助函数（辅助工具，不是标准 flake 输出）。";
  };

  options.flake.modules = {
    nixos = lib.mkOption {
      type = lib.types.lazyAttrsOf lib.types.raw;
      default = { };
      description = "NixOS 模块集合，键名即模块名。";
    };

    homeManager = lib.mkOption {
      type = lib.types.lazyAttrsOf lib.types.raw;
      default = { };
      description = "Home Manager 模块集合，键名即模块名。";
    };
  };
}
