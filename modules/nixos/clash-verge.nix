{ inputs, ... }:
{
  flake.modules.nixos.clash-verge =
    { pkgs, ... }:

    {
      # Clash Verge Rev（mihomo 内核 GUI 客户端）
      # 使用 unstable 频道获取最新版本
      programs.clash-verge = {
        enable = true;
        package = inputs.nixpkgs-unstable.legacyPackages.${pkgs.stdenv.hostPlatform.system}.clash-verge-rev;
        tunMode = true;
        serviceMode = true;
        autoStart = true;
      };

      # Clash 核心 API 命令行工具：测试/切换代理、开关 TUN 与系统代理
      # 用法示例：clashctl test / clashctl use JP-VPS / clashctl tun on / clashctl mode tun
      environment.systemPackages = [
        pkgs.clashctl
      ];
    };
}
