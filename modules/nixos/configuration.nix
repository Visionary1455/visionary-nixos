# 主机级系统配置
# 依赖 nixos-hardware 提供的硬件模块，并根据本机硬件启用对应模块
{ inputs, ... }:
let
  identity = import ../../host/identity.nix;
in
{
  flake.modules.nixos.configuration =
    { pkgs, ... }:
    {
      imports = [
        # === GPU 配置 ===
        # 驱动通过 nixos-hardware 加载，更多选项见:
        # https://github.com/NixOS/nixos-hardware
        #
        # NVIDIA: inputs.nixos-hardware.nixosModules.common-gpu-nvidia
        # AMD:    inputs.nixos-hardware.nixosModules.common-gpu-amd
        inputs.nixos-hardware.nixosModules.common-gpu-amd

        # === CPU 配置 ===
        # 本机为 AMD CPU/核显（故启用 common-cpu-amd / common-gpu-amd）
        # Intel: inputs.nixos-hardware.nixosModules.common-cpu-intel
        inputs.nixos-hardware.nixosModules.common-cpu-amd

        # === 其他通用模块 ===
        inputs.nixos-hardware.nixosModules.common-pc
        inputs.nixos-hardware.nixosModules.common-pc-ssd
      ];

      # 时区
      time.timeZone = "Asia/Shanghai";

      nixpkgs.config.allowUnfree = true;

      # 禁用睡眠/休眠，避免 NUC/台式机挂起问题
      systemd.targets.sleep.enable = false;
      systemd.targets.suspend.enable = false;
      systemd.targets.hibernate.enable = false;
      systemd.targets.hybrid-sleep.enable = false;

      users.users.${identity.username} = {
        isNormalUser = true;
        description = identity.username;
        extraGroups = [
          "networkmanager"
          "input"
          "wheel"
          "video"
          "audio"
          "tss"
        ];
        shell = pkgs.fish;
      };

      system.stateVersion = identity.stateVersion;
    };
}
