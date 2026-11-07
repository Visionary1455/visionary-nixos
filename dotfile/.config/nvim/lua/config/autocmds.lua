-- 自动命令与用户命令（LazyVim 在 VeryLazy 时自动 require）
--
-- 保存前格式化沿用 LazyVim 内置的 autoformat（LSP 客户端按还原格式处理，
-- clangd 与 clang-format 同源，用默认集成即可，无需另写 autocmd）。
-- 这里只保留 LazyVim 覆盖不到的部分：clangd 编译数据库手动重定向。

-- 重新探测 compile_commands.json 并重启 clangd。
-- 重新执行 cmake / bear 生成编译数据库后使用；平时 clangd 会经
-- lua/plugins/clangd.lua 的 root_dir 在每个缓冲区打开时按需定位。
vim.api.nvim_create_user_command('ClangdSetDb', function()
  local clangd = require('config.clangd')
  local db_dir = clangd.compile_commands_dir()

  if db_dir then
    vim.notify('Clangd：使用 ' .. db_dir .. '/compile_commands.json', vim.log.levels.INFO)
  else
    vim.notify('Clangd：未找到 compile_commands.json，已退回启发式模式', vim.log.levels.WARN)
  end

  clangd.refresh()
end, {
  desc = '重新探测 compile_commands.json 并重启 clangd',
})
