-- Mason：跳过自动安装的命令行工具
--
-- Mason 注册表的 stylua/shfmt 等工具是 GitHub 动态链接二进制，NixOS 默认
-- stub-ld 环境无法运行（需 patchelf/FHS）；本机一切外部工具都由系统包提供。
-- 清掉自动安装列表（整体替换，见下方说明），避免每次启动都发起注定失败
-- （或被中断）的安装任务。
-- LSP 服务器不受影响：clangd 明确 mason = false，其余按需手动 :Mason。
return {
  'mason-org/mason.nvim',
  -- 注意：不用 opts_extend（那会做数组拼接），确保 ensure_installed 为空表是
  -- **整体替换**，从而清掉 LazyVim 默认的 stylua/shfmt 自动安装。
  opts = {
    ensure_installed = {},
  },
}
