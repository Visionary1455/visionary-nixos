# DeepSeek Harness 的 NixOS 侧接入（社区 flake github:moraxyc/deepseek-harness.nix，
# 见 flake.nix 的 inputs.deepseek-harness）。
#
# 这个模块做两件事：
#   1. 导入上游的 `nixosModules.default`：把 dsh overlay 挂到 `nixpkgs.overlays`，
#      于是系统 pkgs 里出现 `pkgs.dsh`（含 `pkgs.dsh.bundles.*` / `pkgs.dsh.presets.*`），
#      并声明系统级 `programs.dsh` 与 `services.dsh` 选项（默认都关闭）；
#   2. 用 overlay 覆盖把 `dsh-workspace` 抬到 0.3.0-rc.2（见下方 PATCH 注释）。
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
    { lib, ... }:
    {
      imports = [ inputs.deepseek-harness.nixosModules.default ];

      # --- PATCH：dsh-workspace → 0.3.0-rc.2 -------------------------------------
      # 上游 flake 还没合并 bump（PR #1070 为 0.3.0-rc.2 的自动更新，open），所以
      # 这里在消费侧覆盖 scope 里的 dshSources：
      #   - version / src.hash / pnpmDepsHash 取自 PR #1070 的 _sources/lock.json
      #     （src 的 tag 为上游 dsh-v0.3.0-rc.2）；
      #   - 两个产物 JSON 取自同一提交的 _sources/dsh-workspace/，放在本文件旁的
      #     deepseek-harness/ 目录（subagent-platforms.json 未变，沿用锁里的）。
      # 上游合并后：删掉这个 overlay 与 deepseek-harness/ 目录，并
      # `nix flake update deepseek-harness` 即可。
      # mkAfter 保证本 overlay 排在上游那个（决定 `prev.dsh` 的）之后。
      nixpkgs.overlays = lib.mkAfter [
        (final: prev: {
          dsh = prev.dsh.overrideScope (
            _: scope: {
              dshSources = scope.dshSources // {
                dsh-workspace = scope.dshSources.dsh-workspace // {
                  version = "0.3.0-rc.2";
                  src = final.fetchFromGitHub {
                    owner = "deepseek-ai";
                    repo = "deepseek-harness";
                    tag = "dsh-v0.3.0-rc.2";
                    hash = "sha256-0c8NkpQYQ64CLh2zvP/I0w2QIeQYqSPijsOxE52qMNI=";
                  };
                  pnpmDepsHash = "sha256-oevol6kvPwPsUuzVAzCaDhCf92OFB+hgJVa/0a/0GBg=";
                  artifacts = scope.dshSources.dsh-workspace.artifacts // {
                    "client-commit.json" = ./deepseek-harness/client-commit.json;
                    "optional-bundles.json" = ./deepseek-harness/optional-bundles.json;
                  };
                };
              };
            }
          );
        })
      ];
    };
}
