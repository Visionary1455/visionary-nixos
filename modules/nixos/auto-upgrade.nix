# 每周自动升级系统。
# flake 必须指向「可写仓库」：inputs.self.outPath 是只读的 store 副本，
# 配合 --update-input 时输入更新只存在于临时副本，仓库的 flake.lock 不会变，
# 之后手动 rebuild 还会回退到旧 lock（2026-11-30 的升级 + 手动 rebuild 已验证过）。
{ inputs, ... }:
let
  identity = import ../../host/identity.nix;
in
{
  flake.modules.nixos.auto-upgrade =
    { pkgs, ... }:

    {
      # Scheduled auto upgrade system (this is only for system upgrades,
      # if you want to upgrade cargo\npm\pip global packages, docker containers or different part of the system
      # or get really full system upgrade, use `topgrade` CLI utility manually instead.
      # I recommend running `topgrade` once a week or at least once a month)
      system.autoUpgrade = {
        enable = true;
        operation = "switch"; # If you don't want to apply updates immediately, only after rebooting, use `boot` option in this case
        flake = identity.repoPath;
        # 只更新 nixpkgs；其余 input 保持 lock 中的版本，避免每周把所有不相关依赖
        # 一起滚动（`upgrade = false` 阻止模块自动追加 `--upgrade`）。
        upgrade = false;
        flags = [
          "--update-input"
          "nixpkgs"
        ];
        dates = "weekly";
        # channel = "https://nixos.org/channels/nixos-unstable";
      };

      # 服务以 root 身份在用户仓库里运行：
      # - safe.directory 放行该仓库（否则 git 报 dubious ownership）；
      # - 不传 --commit-lock-file：root 没有 git 身份，且会留下 root 属主的 .git，
      #   升级只更新 flake.lock，提交仍由用户完成；
      # - 升级后把 root 写出的 flake.lock 还给用户，保证之后还能编辑/提交。
      systemd.services.nixos-upgrade.environment = {
        GIT_CONFIG_COUNT = "1";
        GIT_CONFIG_KEY_0 = "safe.directory";
        GIT_CONFIG_VALUE_0 = identity.repoPath;
      };
      systemd.services.nixos-upgrade.serviceConfig.ExecStartPost = [
        "-${pkgs.coreutils}/bin/chown ${identity.username} ${identity.repoPath}/flake.lock"
      ];
    };
}
