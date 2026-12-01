{ ... }:
{
  flake.modules.homeManager.wayvnc =
    {
      config,
      pkgs,
      identity,
      ...
    }:
    let
      configPath = config.sops.templates.wayvnc-config.path;
    in
    {
      # wayvnc 通过 wlroots 协议为 niri 提供屏幕捕获和输入注入。
      home.packages = with pkgs; [
        wayvnc
        wlvncc
      ];

      sops.secrets.wayvnc-password = { };

      # wayvnc 0.10 不支持 password_file，凭据由 sops-nix 注入完整配置。
      sops.templates.wayvnc-config = {
        content = ''
          # wayvnc 配置（home-manager + sops-nix 生成）
          address=0.0.0.0
          port=5900
          enable_auth=true
          relax_encryption=true
          allow_broken_crypto=true
          username=${identity.username}
          password=${config.sops.placeholder.wayvnc-password}
        '';
        path = "${config.xdg.configHome}/wayvnc/config";
      };

      systemd.user.services.wayvnc = {
        Unit = {
          Description = "wayvnc VNC server for niri";
          After = [
            "graphical-session.target"
            "niri.service"
            "sops-nix.service"
          ];
          Requires = [ "sops-nix.service" ];
          PartOf = [ "graphical-session.target" ];
        };
        Service = {
          Type = "simple";
          ExecStart = "${pkgs.wayvnc}/bin/wayvnc --render-cursor --config ${configPath}";
          Restart = "on-failure";
          RestartSec = 3;
        };
        Install.WantedBy = [ "graphical-session.target" ];
      };
    };
}
