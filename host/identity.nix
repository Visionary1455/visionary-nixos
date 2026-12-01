# 主机与用户身份集中定义。
# 修改主机名、架构、用户名或状态版本时只需改这一处；flake 输出、
# NixOS 模块与 Home Manager 均从这里取值。
{
  hostname = "visionary-computer";
  system = "x86_64-linux";
  username = "visionary";
  # stateVersion 只用于状态迁移，保持首次安装时的值；升级系统版本（nixos-26.11）不改它。
  stateVersion = "26.05";

  # 仓库在本机上的可写路径。system.autoUpgrade 以 root 运行，必须指向可写仓库
  # 才能把 flake.lock 的更新落盘（store 里的自引用是只读的）。
  repoPath = "/home/visionary/Documents/visionary-nixos";
}
