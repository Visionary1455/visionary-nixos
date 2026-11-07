-- clangd 与 compile_commands.json 的定位逻辑（被 lua/plugins/clangd.lua 引用）
--
-- clangd 的准确性高度依赖 compile_commands.json，它提供真实的宏定义、include
-- 路径与 C++ 标准。找不到该文件时 clangd 会退回「启发式模式」，此时头文件解析、
-- 模板推导与重构几乎全部失效，因此这里主动查找该文件并显式告知 clangd。
local M = {}

-- CMake/Ninja 默认把编译数据库写在 build/ 这类**子目录**里，只向上遍历祖先目录是
-- 找不到的，因此每一级还要顺带看看这些常见构建目录。
local build_dirs = { 'build', 'build-debug', 'out', '.build', 'cmake-build-debug' }

-- clangd 基础启动参数（--compile-commands-dir 之外的固定部分）
local base_cmd = {
  'clangd',
  '--background-index', -- 后台索引未被编译数据库收录的头文件
  '--completion-style=detailed',
  '--query-driver=**', -- 允许 clangd 调用编译数据库里的编译器获取内置宏
}

--- 从给定目录逐级向上查找 compile_commands.json，到根目录仍未找到则返回 nil。
--- 每一级先看目录本身，再看常见的构建子目录。
---@param dir string 起始目录
---@return string|nil
local function find_compile_commands(dir)
  if dir == nil or dir == '' or vim.fn.isdirectory(dir) == 0 then
    return nil
  end
  if vim.fn.filereadable(dir .. '/compile_commands.json') == 1 then
    return dir
  end
  for _, sub in ipairs(build_dirs) do
    if vim.fn.filereadable(dir .. '/' .. sub .. '/compile_commands.json') == 1 then
      return dir .. '/' .. sub
    end
  end
  local parent = vim.fn.fnamemodify(dir, ':h')
  if parent == dir then
    return nil -- 已到文件系统根目录
  end
  return find_compile_commands(parent)
end

--- 取缓冲区工作区内的 compile_commands.json 所在目录：优先当前文件，其次当前工作目录。
---@param bufnr integer|nil 缓冲区编号，默认当前缓冲区
---@return string|nil
function M.compile_commands_dir(bufnr)
  bufnr = bufnr or 0
  local bufname = vim.api.nvim_buf_get_name(bufnr)
  if bufname ~= '' then
    local dir = find_compile_commands(vim.fs.dirname(bufname))
    if dir then
      return dir
    end
  end
  return find_compile_commands(vim.fn.getcwd())
end

--- 按编译数据库目录生成完整的 clangd 启动命令（每次从零构建，避免共享表被改写）。
--- db_dir 既是 root 也往往就是 compile_commands.json 所在目录。
---@param db_dir string|nil compile_commands.json 所在目录，nil 表示启发式模式
---@return string[]
function M.cmd(db_dir)
  local cmd = { unpack(base_cmd) }
  if db_dir then
    table.insert(cmd, '--compile-commands-dir=' .. db_dir)
  end
  return cmd
end

--- 把当前的 clangd 配置（cmd 中的 --compile-commands-dir）刷新为最新探测结果。
--- vim.lsp.config 传单字段时按合并语义只更新 cmd，filetypes/init_options/settings
--- 仍以 lua/plugins/clangd.lua 里 opts.servers.clangd 的值为准。
--- cmd 只在客户端启动时读取，因此最后需停止运行中的客户端并触发 FileType 事件重挂载。
---@param bufnr integer|nil 重挂载的缓冲区，默认当前缓冲区
function M.refresh(bufnr)
  bufnr = bufnr or 0
  vim.lsp.config('clangd', {
    cmd = M.cmd(M.compile_commands_dir(bufnr)),
  })

  local clients = vim.lsp.get_clients({ name = 'clangd' })
  if #clients > 0 then
    vim.lsp.stop_client(clients, true)
    vim.api.nvim_exec_autocmds('FileType', { buffer = bufnr })
  end
end

return M
