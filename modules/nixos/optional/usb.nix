{ ... }:
{
  flake.modules.nixos.usb =
    {
      config,
      lib,
      pkgs,
      ...
    }:

    {
      # rules 仍是占位规则时启用 usbguard 会封锁所有 USB 设备（含键盘鼠标）。
      assertions = [
        {
          assertion = !(lib.hasInfix "{id}" config.services.usbguard.rules);
          message = "optional/usb.nix：usbguard.rules 仍含 {id} 占位符，请先用 lsusb 填好允许的设备 id，否则启用会封锁所有 USB 设备。";
        }
      ];

      # USB Automounting
      services.gvfs.enable = true;
      # services.udisks2.enable = true;
      # services.devmon.enable = true;

      # Enable USB Guard
      services.usbguard = {
        enable = true;
        dbus.enable = true;
        implicitPolicyTarget = "block";
        # FIXME: set yours pref USB devices (change {id} to your trusted USB device), use `lsusb` command (from usbutils package) to get list of all connected USB devices including integrated devices like camera, bluetooth, wifi, etc. with their IDs or just disable `usbguard`
        rules = ''
          allow id {id} # device 1
          allow id {id} # device 2
        '';
      };

      # Enable USB-specific packages
      environment.systemPackages = with pkgs; [
        usbutils
      ];
    };
}
