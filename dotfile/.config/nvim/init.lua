-- Neovim 配置入口：LazyVim
--
-- 插件策略（module/hm/program/neovim.nix）：
--   - lazy.nvim 与 LazyVim 核心由 nix 锁定，store 路径经 wrapper 引导 init 注入到
--     vim.g.nix_lazy_nvim / vim.g.nix_lazyvim；
--   - 其余插件由 lazy.nvim 首次启动时从 GitHub 克隆到 ~/.local/share/nvim/lazy，
--     版本锁定在 ~/.config/nvim/lazy-lock.json。
--
-- 加载链：config/lazy.lua（require('lazy').setup）→ LazyVim 核心自动加载
-- config/options，并在 VeryLazy 时加载 config/keymaps 与 config/autocmds；
-- lua/plugins/** 汇总为用户插件层，与 LazyVim 默认插件族按 spec 合并。

vim.g.mapleader = ' '
vim.g.maplocalleader = ' '

require('config.lazy')
