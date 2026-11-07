-- lazy.nvim 装配
--
-- spec 第一项固定为 LazyVim 核心：
--   - dir 锁到 nix store（vim.g.nix_lazyvim 由 module/hm/program/neovim.nix 注入），
--     lazy.nvim 不会再自行克隆/升级核心；
--   - import = 'lazyvim.plugins' 拉入 LazyVim 默认插件族：这些插件在首次启动时
--     由 lazy.nvim 从 GitHub 克隆到 ~/.local/share/nvim/lazy 并写 lazy-lock.json。
-- spec 第二项 import 本目录（lua/plugins/**），与默认插件族按名字合并成用户插件层。
-- 没有 vim.g 注入（脱离 nix 环境）时退回 lazy.nvim 官方引导流程。

local lazypath = vim.g.nix_lazy_nvim
if not lazypath then
  lazypath = vim.fn.stdpath('data') .. '/lazy/lazy.nvim'
  if not (vim.uv or vim.loop).fs_stat(lazypath) then
    vim.fn.system({
      'git',
      'clone',
      '--filter=blob:none',
      '--branch=stable',
      'https://github.com/folke/lazy.nvim.git',
      lazypath,
    })
  end
end
vim.opt.rtp:prepend(lazypath)

local lazyvim_spec = { 'LazyVim/LazyVim', import = 'lazyvim.plugins' }
if vim.g.nix_lazyvim then
  lazyvim_spec.dir = vim.g.nix_lazyvim
end

-- nix store 只读：lazy.nvim 的 helptags（docs）任务对「dir 指向本地目录」的
-- 插件不会跳过（store 插件被判定为 is_local），每次 sync 都会尝试往
-- <plugin>/doc/tags 写文件 → store 只读，报 Vim:E152 且在 :Lazy 里显示 Failed。
-- 这两个核心插件的 doc/tags 由 nixpkgs 在构建时生成（rtp 上文档本就可用），
-- 这里把 docs 任务的 skip 包一层：dir 在 /nix/store/ 下时直接跳过。
-- 注意依赖 lazy 内部结构（lazy.manage.task.plugin），升级 lazy.nvim 后需复核。
local ok_docs_task, plugin_tasks = pcall(require, 'lazy.manage.task.plugin')
if ok_docs_task and type(plugin_tasks.docs) == 'table' then
  local lazy_skip = plugin_tasks.docs.skip
  plugin_tasks.docs.skip = function(plugin, opts)
    if (plugin.dir or ''):sub(1, 11) == '/nix/store/' then
      return true -- nix store 只读，doc/tags 已随构建生成，无需重建
    end
    return lazy_skip(plugin, opts)
  end
end

require('lazy').setup({
  lazyvim_spec,
  { import = 'plugins' },
}, {
  -- 与 LazyVim starter 保持一致
  install = {
    colorscheme = { 'tokyonight', 'habamax' },
  },
  checker = {
    -- 关闭启动时的插件更新检查：版本变化交给 lazy-lock.json 与 nix 锁定
    enabled = false,
  },
})
