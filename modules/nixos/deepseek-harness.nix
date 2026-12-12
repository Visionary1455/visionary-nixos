# DeepSeek Harness 的 NixOS 侧接入（社区 flake github:moraxyc/deepseek-harness.nix，
# 见 flake.nix 的 inputs.deepseek-harness）。
#
# 这个模块只做一件事：导入上游的 `nixosModules.default`。它会
#   1. 把 dsh overlay 挂到 `nixpkgs.overlays`，于是系统 pkgs 里出现 `pkgs.dsh`
#      （含 `pkgs.dsh.bundles.*` / `pkgs.dsh.presets.*`）；
#   2. 声明系统级 `programs.dsh` 与 `services.dsh` 选项（默认都关闭）。
#
# overlay 必须挂在 NixOS 侧：home-manager 开了 `useGlobalPkgs`，HM 的 pkgs 就是
# 这里的 pkgs；modules/home/deepseek-harness.nix 里的 `pkgs.dsh.bundles.web-app`
# 与上游 HM 模块内部的 `pkgs.dsh.mkDshRuntime` 都依赖它。
#
# 本机不使用系统级 `services.dsh`：它跑 systemd DynamicUser、`DSH_HOME` 指向
# `/var/lib/dsh/home`，与 CLI 的 `~/.dsh` 是两套数据。用户级 Web 服务在
# modules/home/deepseek-harness.nix 里（单元名 `dsh-web`）。
{ inputs, ... }:
{
  flake.modules.nixos.deepseek-harness =
    { ... }:
    {
      imports = [ inputs.deepseek-harness.nixosModules.default ];
    };
}
