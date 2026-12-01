{ ... }:
{
  flake.modules.homeManager.frpc =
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
          # always：开机时用户级 network-online.target 并不会真的等网络就绪，
          # 首次连接失败（非零退出）必须靠重启重试；显式 stop 仍会生效。
          Restart = "always";
          RestartSec = 5;
          NoNewPrivileges = true;
          PrivateTmp = true;
          ProtectSystem = "strict";
          ProtectHome = "read-only";
        };
        # 开机自启：此前缺这条，frpc.service 只会被 Web 面板手动 restart 拉起，
        # 机器重启后隧道一直是断的（frpc-web 自己 enabled，但 frpc 没有）。
        Install.WantedBy = [ "default.target" ];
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
    };
}
