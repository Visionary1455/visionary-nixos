-- 调试：nvim-dap + nvim-dap-ui，适配器为 LLDB 自带的 lldb-dap
--
-- 选 LLDB 而非 GDB 的原因：LLDB 对 C++ 模板、运算符重载、表达式求值的支持更完整，
-- 且 lldb-dap 是 LLVM 自带的 DAP 服务端（pkgs.lldb 提供），无需额外下载二进制。
--
-- 这里刻意手写适配器而不用 nvim-dap-lldb 插件：后者只支持 codelldb 的「子进程监听
-- --port 再回连」架构，而 lldb-dap 自身就是 DAP 服务端、通过 stdio 直接对话，
-- 两者协议流程不兼容（nixpkgs 也没有 codelldb）。
--
-- 前提：以 Debug 或 RelWithDebInfo 构建，否则二进制里没有调试信息。
--   cmake -B build -DCMAKE_BUILD_TYPE=RelWithDebInfo
local cpp_filetypes = { 'cpp', 'c', 'cuda' }

--- 以「当前文件」为目标的启动配置
local function cpp_config(program)
  return {
    name = '调试当前文件',
    type = 'lldb',
    request = 'launch',
    program = program,
    cwd = '${workspaceFolder}',
    args = {},
    stopOnEntry = false,
    runInTerminal = false,
    env = {},
  }
end

return {
  {
    'mfussenegger/nvim-dap',
    dependencies = {
      'rcarriga/nvim-dap-ui',
      'nvim-neotest/nvim-nio', -- dap-ui 的异步依赖
    },
    -- <localleader> 前缀下统一放置调试键位
    keys = {
      { '<localleader>d', function() require('dapui').toggle() end, desc = '调试：打开/关闭 dap-ui' },
      { '<localleader>b', function() require('dap').toggle_breakpoint() end, desc = '调试：切换断点' },
      { '<localleader>B', function() require('dap').set_breakpoint(vim.api.nvim_buf_get_name(0), vim.fn.line('.')) end, desc = '调试：在当前行设置断点' },
      { '<localleader>c', function() require('dap').continue() end, desc = '调试：继续' },
      { '<localleader>n', function() require('dap').step_over() end, desc = '调试：单步跳过' },
      { '<localleader>i', function() require('dap').step_into() end, desc = '调试：单步进入' },
      { '<localleader>o', function() require('dap').step_out() end, desc = '调试：单步跳出' },
      { '<localleader>x', function() require('dap').terminate() end, desc = '调试：结束调试' },
      { '<localleader>r', function() require('dap').restart() end, desc = '调试：重启' },
      { '<localleader>R', function() require('dapui').run({
          type = 'executable',
          request = 'launch',
          name = '调试指定可执行文件',
          program = '${input}',
          cwd = '${workspaceFolder}',
        }) end, desc = '调试：选择要运行的可执行文件' },
    },
    config = function()
      local dap = require('dap')
      local dapui = require('dapui')

      -- lldb-dap 由 PATH 提供（extraPackages 里的 pkgs.lldb），stdio 直连
      dap.adapters.lldb = {
        type = 'executable',
        command = 'lldb-dap',
        name = 'lldb',
      }

      for _, ft in ipairs(cpp_filetypes) do
        dap.configurations[ft] = { cpp_config('${file}') }
      end

      dapui.setup()
      -- 启动会话时打开 UI，退出时收起
      dap.listeners.after.event_initialized['dapui_config'] = function()
        dapui.open()
      end
      dap.listeners.before.event_terminated['dapui_config'] = function()
        dapui.close()
      end
      dap.listeners.before.event_exited['dapui_config'] = function()
        dapui.close()
      end
    end,
  },
}
