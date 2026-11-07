-- 语言服务器：C/C++ 使用 clangd（挂在 LazyVim 的 nvim-lspconfig 集成上）
--
-- clangd 二进制来自系统 clang-tools（module/hm/program/neovim.nix 的 extraPackages），
-- 因此 mason = false，不动 Mason 的自动安装。
-- 不同于静态 cmd：root_dir 里按缓冲区重新探测 compile_commands.json——
--   - 从工程目录之外启动 nvim 时，cwd 未必是工程目录，静态探测会拿错数据库；
--   - nvim 0.11+ 会按 root_dir 为每个工作区独立启动客户端，跨项目切换时各自
--     使用各自的 compile_commands.json，不再需要「关闭全部重来」的老方案。
return {
  'neovim/nvim-lspconfig',
  opts = {
    servers = {
      clangd = {
        mason = false,
        filetypes = { 'c', 'cpp', 'objc', 'objcpp', 'cuda' },
        -- cmd 的固定部分在 config/clangd.lua；此处静态量仅作兜底，
        -- 实际启动前会由 root_dir 注入 --compile-commands-dir=...
        cmd = { 'clangd', '--background-index', '--completion-style=detailed', '--query-driver=**' },
        --- 每个缓冲区在启用 LSP 前被调用一次：先刷新全局 clangd 配置里的
        --- --compile-commands-dir，再给出该缓冲区的工作区根目录。数据库未找到时
        --- 退回常见工程标记（启发式模式，与 lspconfig 原生行为一致）。
        root_dir = function(bufnr, on_dir)
          local clangd = require('config.clangd')
          local db_dir = clangd.compile_commands_dir(bufnr)

          vim.lsp.config('clangd', {
            cmd = clangd.cmd(db_dir),
          })

          if db_dir then
            on_dir(db_dir)
            return
          end

          local fallback = vim.fs.root(bufnr, { '.git', 'compile_flags.txt', 'Makefile' })
            or vim.fs.dirname(vim.api.nvim_buf_get_name(bufnr))
          if fallback and fallback ~= '' then
            on_dir(fallback)
          end
        end,
        init_options = {
          -- 找不到 compile_commands.json 时的兜底编译参数，按项目实际标准调整
          fallbackFlags = '-std=c++20',
          clangdFileStatus = true, -- 在状态栏显示后台索引进度
        },
        settings = {
          clangd = {
            diagnostics = {
              -- 头文件里大量 unused 噪音没有价值，只保留真正影响代码的诊断
              unusedIncludes = 'None',
              missingIncludes = 'None',
            },
          },
        },
      },
    },
  },
}
