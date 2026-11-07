-- 通用键位（LazyVim 在 VeryLazy 时自动 require）
--
-- 只保留 LazyVim 默认未提供或行为不同的项；与默认冲突处以注释说明取舍。
-- LazyVim 已提供的常用键位（不再重复映射，可以用 :Lazy keys 查看全集）：
--   gd/gr/gI/K：LSP 跳转与悬浮文档；<leader>cr：重命名；<leader>ca：快速修复；
--   gl：行内诊断详情；<leader>ff / <leader>sg 等：文件与文本查找（snacks.picker）；
--   <leader>e：文件树；<leader>bd：删除缓冲区；<leader>uf：关闭保存前自动格式化。

local map = vim.keymap.set
local opts = { noremap = true, silent = true }

-- 窗口跳转：不带修饰键的 hjkl 在 normal 模式下移动光标，Ctrl 版用于切窗口
map('n', '<C-h>', '<C-w>h', opts)
map('n', '<C-j>', '<C-w>j', opts)
map('n', '<C-k>', '<C-w>k', opts)
map('n', '<C-l>', '<C-w>l', opts)

-- 窗口操作：<leader>w 即 <C-w> 前缀（LazyVim 默认相同），细分操作挂在 <leader>w 下。
-- 不再用 <leader>o/v/s/q 的一字键 —— <leader>q 会劫持 LazyVim 的退出前身，
-- <leader>s 会劫持其「查找」前身，都已改走 <leader>w 前缀。
map('n', '<leader>wo', '<C-w>o', { noremap = true, silent = true, desc = '窗口：只保留当前窗口' })
map('n', '<leader>wv', '<C-w>v', { noremap = true, silent = true, desc = '窗口：垂直分屏' })
map('n', '<leader>ws', '<C-w>s', { noremap = true, silent = true, desc = '窗口：水平分屏' })
map('n', '<leader>wq', '<C-w>q', { noremap = true, silent = true, desc = '窗口：关闭当前窗口' })
map('n', '<leader>w=', '=', { noremap = true, silent = true, desc = '窗口：等分' })

-- 标签页
map('n', '<leader>tn', '<Cmd>tabnew<CR>', { noremap = true, silent = true, desc = '标签页：新建' })
map('n', '<leader>tc', '<Cmd>tabclose<CR>', { noremap = true, silent = true, desc = '标签页：关闭' })
map('n', '<leader>tp', '<Cmd>tabprevious<CR>', { noremap = true, silent = true, desc = '标签页：上一个' })
map('n', '<leader>tnx', '<Cmd>tabnext<CR>', { noremap = true, silent = true, desc = '标签页：下一个' })
map('n', '<leader>tm', '<Cmd>tabmove<CR>', { noremap = true, silent = true, desc = '标签页：移动' })

-- 缓冲区编号跳转（<leader>bd 由 LazyVim 默认提供，删除缓冲区走它）
for i = 1, 9 do
  map('n', '<leader>' .. i, function()
    vim.cmd('buffer ' .. i)
  end, { desc = '缓冲区：第 ' .. i .. ' 个' })
end

-- 复制/粘贴直接与系统剪贴板交互（clipboard = unnamedplus 已生效，此处是快捷入口）
map('n', '<leader>y', '"+y', opts)
map('n', '<leader>p', '"+p', opts)

-- 清除搜索高亮。原 <leader>gh 与 LazyVim/Gitsigns 的 hunk 操作前缀冲突，改用 \
map('n', '\\', '<Cmd>nohlsearch<CR>', { desc = '清除搜索高亮' })

-- 在窗口间上下移动（不改变当前窗口尺寸）
map('n', '<S-j>', '<Cmd>wincmd j<CR>', { noremap = true, silent = true, desc = '移动到下方窗口' })
map('n', '<S-k>', '<Cmd>wincmd k<CR>', { noremap = true, silent = true, desc = '移动到上方窗口' })
