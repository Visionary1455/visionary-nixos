# Neovim：LazyVim 发行版
#
# 分层插件策略：
#   - lazy.nvim 与 LazyVim 核心由 nix 锁定（nixpkgs vimPlugins，版本随 flake.lock）：
#     它们经 wrapper 的 packpath 进入 runtimepath，框架本身可离线启动、不漂移；
#   - LazyVim 标准插件族（snacks.nvim、blink.cmp、nvim-treesitter、lualine 等）由
#     lazy.nvim 首次启动时从 GitHub 克隆到 ~/.local/share/nvim/lazy，版本写入
#     ~/.config/nvim/lazy-lock.json（home-manager 对该目录逐文件建链、目录本身
#     可写，lockfile 不受 HM 管理，可提交进 dotfile 以复现插件版本）。
#   - 包含配置行为的 Lua 全部写在 dotfile/.config/nvim（LazyVim starter 布局），
#     本模块只负责「装什么、让 nvim 找得到什么」。
{ ... }:
{
  flake.modules.homeManager.neovim =
    { pkgs, dotfile_dir, ... }:
    {
      programs.neovim = {
        enable = true;

        # 让 git 等外部工具默认调用 nvim（仅写入用户会话变量，不影响系统环境）
        defaultEditor = true;

        # home-manager 默认会把 provider 桩代码写进 ~/.config/nvim/init.lua，
        # 与本模块镜像整个 nvim 目录的做法冲突；改为经 wrapper 参数注入，
        # 从而保证 ~/.config/nvim 只由 dotfile 决定。
        sideloadInitLua = true;

        # 经 wrapper 引导 init（--cmd dofile，早于用户 init.lua 执行）把两个核心
        # 插件的 store 路径暴露成 vim.g 变量；dotfile 的 lua/config/lazy.lua 用它们
        # 作 lazy spec 的 dir，lazy.nvim 便不会重复克隆/升级这两个核心件。
        initLua = ''
          vim.g.nix_lazy_nvim = "${pkgs.vimPlugins.lazy-nvim}"
          vim.g.nix_lazyvim = "${pkgs.vimPlugins.LazyVim}"
        '';

        # 注入到 nvim wrapper 的 PATH 后缀，保证 LSP、格式化、查找、调试器都能被
        # 找到；gcc 提供 cc 与 g++，用于 treesitter 在首次打开文件时编译 parser。
        # tree-sitter 是 nvim treesitter main 分支的必备 CLI（parser.c 生成与编译都
        # 靠它）；nix 版必须是静态/携 loader 版本，LazyVim 见 PATH 有此命令就不会再
        # 用 mason 装 GitHub 动态链接版（NixOS 下 stub-ld 无法执行，会导致 parser
        # 编译失败）。
        extraPackages = with pkgs; [
          clang-tools
          cmake
          ninja
          lldb
          fzf
          ripgrep
          fd
          git
          which
          gnumake
          gcc
          tree-sitter
        ];

        # 仅声明 lazy.nvim 框架与 LazyVim 核心两件套。以裸包名声明（不写 config），
        # 行为配置全部在 dotfile；其余插件交给 lazy.nvim 运行时管理。
        plugins = with pkgs.vimPlugins; [
          lazy-nvim
          LazyVim
        ];
      };

      # Lua 配置整体从 dotfile 镜像到 ~/.config/nvim（逐文件软链接，仓库内修改即生效；
      # 目录本身可写，lazy.nvim 生成的 lazy-lock.json 会落在这里且不会与 HM 冲突）
      home.file.".config/nvim" = {
        source = dotfile_dir + "/.config/nvim";
        recursive = true;
      };
    };
}
