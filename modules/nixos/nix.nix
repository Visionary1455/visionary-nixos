{ ... }:
{
  flake.modules.nixos.nix =
    { config, lib, ... }:

    {
      nix = {
        settings = {
          auto-optimise-store = true;
          # 允许 flake 自带的 nixConfig 无需交互确认即生效（本仓库用它在系统 nix.settings
          # 生效前也走国内镜像，见 flake.nix 的 nixConfig）。代价是任何被求值的 flake 都能
          # 设置 nix.conf 项（含 substituters），若只信任本仓库可改为手动确认一次。
          accept-flake-config = true;
          experimental-features = [
            "nix-command"
            "flakes"
            "configurable-impure-env"
          ];
          substituters = [
            "https://mirrors.tuna.tsinghua.edu.cn/nix-channels/store"
            "https://mirror.iscas.ac.cn/nix-channels/store"
            "https://cache.nixos.org/"
            # github:moraxyc/deepseek-harness.nix 的官方缓存：dsh（含数百个 bundle）
            # 是 pnpm/Node 构建，没有缓存时首次 rebuild 要拉大量依赖。密钥取自其
            # flake.nix 的 nixConfig（只追加，不覆盖上面的镜像）。
            "https://deepseek-harness-nix.cachix.org"
          ];
          trusted-public-keys = [
            "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
            "hyprland.cachix.org-1:a7pgxzMz7+chwVL3/pzj6jIBMioiJM7ypFP8PwtkuGc="
            "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
            "deepseek-harness-nix.cachix.org-1:5NrkwLN9veNMhiINtU5ZeV4isXFhFsOwn6Ms7J1M+TA="
          ];
          # 增大下载缓存，防止大文件下载中断 (500MB)
          download-buffer-size = 524288000;

          connect-timeout = 5;
          fallback = true;

          # 允许 GOPROXY 穿透沙箱（解决国内网络 proxy.golang.org 不可达问题）
          # impure-env 仅影响构建时环境，不破坏整体纯度
          # 注意：每项必须写成 name=value，= 两侧不能有空格，否则会被静默解析成空映射；
          # 多项用空格分隔。
          # NIX_NPM_REGISTRY 是 nixpkgs fetchNpmDeps/fetchPnpmDeps 认的 npm 镜像开关
          # （会转成 pnpm/npm 的 --registry）。直连 registry.npmjs.org 在本机大量
          # ECONNRESET（dsh 的 pnpm 依赖 FOD 两次都卡在大包下载），npmmirror 内容
          # 与官方一致、哈希不变；若某个新包在镜像上还没同步，临时去掉该项再构建。
          "impure-env" = "GOPROXY=https://goproxy.cn,direct NIX_NPM_REGISTRY=https://registry.npmmirror.com";
        };
      };

      # GitHub token：原先通过 /etc/nix/github-access-tokens 引入，但该文件
      # 本机并不存在，include 一直空转，已移除。需要提升 GitHub 速率限制时，
      # 用 sops 生成该文件，再恢复：
      #   nix.extraOptions = "!include /etc/nix/github-access-tokens";
      environment.variables = {
        NIXPKGS_ALLOW_UNFREE = "1";
        GOPROXY = "https://goproxy.cn,direct";
        WEBKIT_DISABLE_DMABUF_RENDERER = 0;
      };

      systemd.services.nix-daemon.environment = {
        GOPROXY = "https://goproxy.cn,direct";
      };
    };
}
