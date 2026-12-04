{
  writeShellApplication,
  python3,
  glib,
  gsettings-desktop-schemas,
  curl,
  cacert,
}:

let
  # gsettings 只在包内查找代理 schema，避免依赖系统是否安装了 GNOME schema。
  schemaDir = "${gsettings-desktop-schemas}/share/gsettings-schemas/${gsettings-desktop-schemas.name}/glib-2.0/schemas";
in
writeShellApplication {
  name = "clashctl";

  runtimeInputs = [
    python3
    glib
    curl
  ];

  text = ''
    export GSETTINGS_SCHEMA_DIR="${schemaDir}"
    export SSL_CERT_FILE="${cacert}/etc/ssl/certs/ca-bundle.crt"
    export CURL_CA_BUNDLE="$SSL_CERT_FILE"
    exec ${python3}/bin/python3 ${./clashctl.py} "$@"
  '';

  meta = {
    description = "通过 Clash 核心 API 测试/切换代理，并切换 TUN 或系统代理";
  };
}
