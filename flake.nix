{
  description = "Visionary's NixOS configuration";

  # 让首次 `nixos-rebuild`（此时系统级 nix.settings 尚未生效）也走国内镜像。
  # extra- 前缀是「追加」而非覆盖：默认的 cache.nixos.org 仍保留，镜像内容由
  # 默认信任的 cache.nixos.org-1 签名，因此无需额外公钥即可使用。
  # 注意：这类设置不在 Nix 的白名单内，需要 `accept-flake-config` 才会自动生效，
  # 否则交互式会提示、非交互式会忽略（见 modules/nixos/nix.nix）。
  nixConfig = {
    extra-substituters = [
      "https://mirrors.tuna.tsinghua.edu.cn/nix-channels/store"
      "https://mirror.iscas.ac.cn/nix-channels/store"
      # deepseek-harness.nix 的 cachix：dsh 的 pnpm 依赖 FOD 里含一个
      # cdn.sheetjs.com 的 tarball，国内直连基本必失败（ECONNRESET），
      # 只能靠缓存把该 FOD 拉下来。系统级 nix.settings 里也配了同一份。
      "https://deepseek-harness-nix.cachix.org"
    ];
    extra-trusted-public-keys = [
      "deepseek-harness-nix.cachix.org-1:5NrkwLN9veNMhiINtU5ZeV4isXFhFsOwn6Ms7J1M+TA="
    ];
  };

  inputs = {
    # === 核心：nixpkgs 与 Home Manager ===
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.11";
    # nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # === Dendritic 模式基础设施 ===
    # flake-parts：让每个 .nix 文件都成为可组合的 flake 模块。
    # import-tree：递归收集 modules/ 下所有文件，无需手写 imports 清单。
    flake-parts.url = "github:hercules-ci/flake-parts";
    import-tree.url = "github:vic/import-tree";

    # === 硬件与桌面环境 ===
    nixos-hardware = {
      url = "github:NixOS/nixos-hardware/master";
      # 消掉 nixos-hardware 自带的 nixpkgs 锁（其模块不使用该 input）。
      inputs.nixpkgs.follows = "nixpkgs";
    };
    quickshell = {
      url = "git+https://git.outfoxxed.me/quickshell/quickshell";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    dms = {
      url = "github:AvengeMedia/DankMaterialShell";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # === 用户机密 ===
    sops-nix = {
      url = "git+https://gh-proxy.com/https://github.com/Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # === AI 工具与技能 ===
    # Nix/NixOS/Home Manager 等主题的 AI agent 技能集合。其 Home Manager 模块
    # 会把技能安装到 ~/.config/opencode/skills（OpenCode 用户级技能目录）。
    # follows 避免重复拉取 nixpkgs 与 home-manager。
    nix-skills = {
      url = "github:olafkfreund/nix-skills";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };

    # DeepSeek Harness（命令 dsh）的社区打包：提供 NixOS/Home Manager 模块、
    # 声明式 profile 与 bundle（插件）目录、可选桌面应用。nixpkgs 26.11 里虽有
    # deepseek-harness 包（0.2.2-rc.3），但没有服务与声明式 profile，故用该 flake。
    # follows 复用本仓库的 nixpkgs：其 overlay 只用 final.lib/pkgs 求值，已在
    # 26.11 上验证可用（dsh 0.2.3-alpha.4）；若上游改用更新 nixpkgs 才有的属性
    # 导致求值失败，删掉 follows 让它自带 nixpkgs-unstable 即可。
    deepseek-harness = {
      url = "github:moraxyc/deepseek-harness.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # opencode 2（V2 CLI，安装为 opencode2 命令，nixpkgs 里的 opencode 仍是 1.x）。
    # 不做 nixpkgs follows：本仓库锁定的 nixpkgs-unstable 较旧、缺
    # installAgentSkills 等参数，而该 flake 求值 packages 集合时会强制求值全部
    # 包的 meta，导致整个集合求值失败；沿用其自带的 nixpkgs 即可。
    llm-agents.url = "github:numtide/llm-agents.nix";
  };

  # 全部配置都在 modules/ 里：import-tree 递归把每个 .nix 文件当作 flake-parts
  # 模块导入，新增文件即自动生效，无需修改本文件。
  outputs = inputs: inputs.flake-parts.lib.mkFlake { inherit inputs; } (inputs.import-tree ./modules);
}
