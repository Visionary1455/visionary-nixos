-- 语法解析（treesitter）：在 LazyVim 默认语言清单上补 C/C++ 系
--
-- LazyVim 15 的 ensure_installed 不含 cpp/cmake/objc，这里按项目需要补全。
-- parser 的下载、生成与编译由 nvim-treesitter main 分支驱动：依赖 PATH 上的
-- tree-sitter CLI（nix 侧提供，见 home/program/neovim.nix）与 gcc 的 cc，
-- 编译结果落 ~/.local/share/nvim/lazy/nvim-treesitter/parser/。
return {
  'nvim-treesitter/nvim-treesitter',
  opts_extend = { 'ensure_installed' },
  opts = {
    ensure_installed = { 'cpp', 'cmake', 'objc' },
  },
}
