{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  python3,
  systemd,
  makeWrapper,
}:

stdenvNoCC.mkDerivation {
  pname = "frpc-web";
  version = "unstable-2026-09-05";

  src = fetchFromGitHub {
    owner = "atanzhen";
    repo = "frpc-web";
    rev = "ecbd96c72d2b83e2536bf76a39001ff6a2a7837a";
    hash = "sha256-GVePyUORdm5ue2uTZ9+j7P+PLbsCTZxJ7DZxG6L+6e0=";
  };

  nativeBuildInputs = [ makeWrapper ];
  dontBuild = true;

  postPatch = ''
    substituteInPlace frpc_web.py \
      --replace-fail 'FRPC_BIN    = os.path.join(FRPC_DIR, "frpc")' \
        'FRPC_BIN    = os.environ.get("FRPC_BIN", os.path.join(FRPC_DIR, "frpc"))' \
      --replace-fail "ADMIN_PASSWORD = os.environ.get('FRP_ADMIN_PASSWORD', \"8787387Ww\")" \
        'ADMIN_PASSWORD = os.environ["FRP_ADMIN_PASSWORD"]' \
      --replace-fail "HTTPServer(('0.0.0.0', WEB_PORT), FrpHandler)" \
        "HTTPServer(('0.0.0.0', WEB_PORT), FrpHandler)" \
      --replace-fail 'print(f"Admin Password: {ADMIN_PASSWORD}")' \
        'print("Admin password is supplied through FRP_ADMIN_PASSWORD")'
  '';

  installPhase = ''
    runHook preInstall
    install -Dm644 frpc_web.py "$out/share/frpc-web/frpc_web.py"
    mkdir -p "$out/bin" "$out/libexec/frpc-web-tools"

    cat > "$out/libexec/frpc-web-tools/systemctl" <<'EOF'
    #!${stdenvNoCC.shell}
    # restart/stop 会切断 frpc 隧道。若这次请求是经 frps 的 17600 端口转发进来的
    # （而非内网直连 7600），同步执行会让浏览器永远收不到响应，面板只显示"操作失败"。
    # 因此把这两个子命令延迟 2 秒交给瞬时定时器，先让 HTTP 响应走完隧道再动 frpc；
    # is-active 等只读子命令保持同步。
    for arg in "$@"; do
      case "$arg" in
        restart | stop)
          exec ${systemd}/bin/systemd-run --user --collect --on-active=2 \
            ${systemd}/bin/systemctl --user "$@"
          ;;
      esac
    done
    exec ${systemd}/bin/systemctl --user "$@"
    EOF
    cat > "$out/libexec/frpc-web-tools/journalctl" <<'EOF'
    #!${stdenvNoCC.shell}
    exec ${systemd}/bin/journalctl --user "$@"
    EOF
    chmod +x "$out/libexec/frpc-web-tools/systemctl" "$out/libexec/frpc-web-tools/journalctl"

    makeWrapper ${python3}/bin/python3 "$out/bin/frpc-web" \
      --add-flags "$out/share/frpc-web/frpc_web.py" \
      --prefix PATH : "$out/libexec/frpc-web-tools"
    runHook postInstall
  '';

  meta = {
    description = "Web UI for managing an frpc client";
    homepage = "https://github.com/atanzhen/frpc-web";
    license = lib.licenses.gpl3Only;
    mainProgram = "frpc-web";
    platforms = lib.platforms.linux;
  };
}
