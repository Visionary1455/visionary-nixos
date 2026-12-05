# systemd 日志容量上限。
# 不设置时 SystemMaxUse 默认为文件系统的 10%（本机 945G 的 / 约合 94G），
# sshd 被公网爆破（见 frpc 的 ssh 隧道）之类的日志可以一直涨到上限。
# 这里显式限制到 2G，超出后按时间自动轮转淘汰最旧日志。
# 注意：NixOS 26.11 已移除 services.journald.extraConfig，
# 等价写法是 services.journald.settings.Journal（下发给 journald.conf 的 [Journal] 段）。
{ ... }:
{
  flake.modules.nixos.journald =
    { ... }:

    {
      services.journald.settings.Journal.SystemMaxUse = "2G";
    };
}
