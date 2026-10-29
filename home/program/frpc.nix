{
  config,
  lib,
  pkgs,
  ...
}:
let
  frpcWeb = pkgs.callPackage ../../overlays/frpc-web.nix { };
  frpcConfig = "${config.xdg.stateHome}/frpc-web/frpc.toml";
  frpcData = "${config.xdg.stateHome}/frpc-web";
  webPasswordFile = "${config.xdg.configHome}/frpc-web.env";
in

{
  home.packages = [ frpcWeb ];

  home.activation.createFrpcWebState = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    mkdir -p "${frpcData}"
  '';

  systemd.user.services.frpc = {
    Unit = {
      Description = "frp client";
      After = [ "network-online.target" ];
    };
    Service = {
      Type = "simple";
      ExecStart = "${pkgs.frp}/bin/frpc -c ${frpcConfig}";
      Restart = "on-failure";
      RestartSec = 5;
      NoNewPrivileges = true;
      PrivateTmp = true;
      ProtectSystem = "strict";
      ProtectHome = "read-only";
    };
  };

  systemd.user.services.frpc-web = {
    Unit = {
      Description = "frpc web manager";
      After = [ "network-online.target" ];
      ConditionPathExists = webPasswordFile;
    };
    Service = {
      Type = "simple";
      Environment = [
        "FRPC_DIR=${frpcData}"
        "FRPC_BIN=${pkgs.frp}/bin/frpc"
        "SERVICE_NAME=frpc"
        "WEB_PORT=7600"
      ];
      EnvironmentFile = "-${webPasswordFile}";
      ExecStart = "${frpcWeb}/bin/frpc-web";
      Restart = "on-failure";
      RestartSec = 5;
      NoNewPrivileges = true;
      PrivateTmp = true;
      ProtectSystem = "strict";
      ProtectHome = "read-only";
      ReadWritePaths = [ frpcData ];
    };
    Install.WantedBy = [ "default.target" ];
  };
}
