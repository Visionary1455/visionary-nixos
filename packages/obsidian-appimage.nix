# Obsidian 官方 AppImage 的声明式包装（不使用 nixpkgs 里的 obsidian 包）。
#
# 更新流程：
#   1. 改下面的 version；
#   2. 取新 hash（会下载 AppImage 并输出 SRI hash）：
#        nix store prefetch-file --json \
#          "https://github.com/obsidianmd/obsidian-releases/releases/download/v<version>/Obsidian-<version>.AppImage" \
#        | jq -r .hash
#      或 nix-prefetch-url（得到 base32，再用 nix hash convert 转 SRI）；
#   3. 用输出替换 hash，重新 build。
{
  appimageTools,
  fetchurl,
  lib,
  runCommand,
  writeShellScriptBin,
}:
let
  pname = "obsidian";
  version = "1.15.1";

  src = fetchurl {
    url = "https://github.com/obsidianmd/obsidian-releases/releases/download/v${version}/Obsidian-${version}.AppImage";
    hash = "sha256-UV/0m7Jj0IhBBprcRgAtrpRWLlBB+3dis6Hct74QpRo=";
  };

  # AppImage 内自带 512x512 图标，提取后装进 hicolor 主题
  extracted = appimageTools.extract { inherit pname version src; };

  # FHS 包装后的 AppImage 启动器。pname 加 -appimage 后缀：
  # 1) 避免与 nixpkgs 的 obsidian 属性冲突；2) 避免与下面的 obsidian 启动脚本同名。
  appimage = appimageTools.wrapType2 {
    pname = "obsidian-appimage";
    inherit version src;
  };

  launcher = writeShellScriptBin pname ''
    if [ "$1" = "--version" ] || [ "$1" = "-v" ]; then
      echo "obsidian ${version}"
      exit 0
    fi

    # 强制原生 Wayland（Electron/Chromium）：显式 ozone 平台，环境变量作为自动检测兜底。
    export ELECTRON_OZONE_PLATFORM_HINT="auto"

    # --no-sandbox 与官方 AppImage 的 .desktop 一致；FHS 里 chrome-sandbox 无法 setuid，
    # 带 sandbox 会启动失败。
    exec ${appimage}/bin/obsidian-appimage \
      --ozone-platform=wayland \
      --class=obsidian \
      --no-sandbox \
      "$@"
  '';
in
runCommand "${pname}-${version}"
  {
    meta = {
      description = "Obsidian knowledge base and Markdown notes (official AppImage)";
      homepage = "https://obsidian.md";
      license = lib.licenses.unfree;
      sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
      platforms = lib.platforms.linux;
      mainProgram = pname;
    };
  }
  ''
    mkdir -p $out/bin $out/share/icons/hicolor/512x512/apps
    ln -s ${launcher}/bin/${pname} $out/bin/${pname}

    # Waybar/启动器按 app_id 找图标：同时装 obsidian 与官方 AppImage 里的
    # md.obsidian.Obsidian，覆盖 --class 生效/不生效两种情况。
    icon=${extracted}/usr/share/icons/hicolor/512x512/apps/obsidian.png
    cp "$icon" $out/share/icons/hicolor/512x512/apps/obsidian.png
    cp "$icon" $out/share/icons/hicolor/512x512/apps/md.obsidian.Obsidian.png
  ''
