# 官方 AppImage 版 Obsidian（Home Manager 模块）。
# 包定义在 packages/obsidian-appimage.nix：fetchurl 固定版本 + sha256，
# appimageTools.wrapType2 包装，并用启动脚本强制 Wayland。
{ ... }:
{
  flake.modules.homeManager.obsidian =
    { pkgs, ... }:
    {
      home.packages = [ pkgs.obsidian-appimage ];

      # 图标装进用户 hicolor 主题：Waybar/noctalia 等按 app_id 查找图标。
      # 同时安装 obsidian 与官方 AppImage 里的 md.obsidian.Obsidian，
      # 覆盖 --class=obsidian 生效/不生效两种情况。
      xdg.dataFile = {
        "icons/hicolor/512x512/apps/obsidian.png".source =
          "${pkgs.obsidian-appimage}/share/icons/hicolor/512x512/apps/obsidian.png";
        "icons/hicolor/512x512/apps/md.obsidian.Obsidian.png".source =
          "${pkgs.obsidian-appimage}/share/icons/hicolor/512x512/apps/md.obsidian.Obsidian.png";
      };

      xdg.desktopEntries.obsidian = {
        name = "Obsidian";
        genericName = "Markdown Notes";
        comment = "Knowledge base and Markdown notes";
        exec = "${pkgs.obsidian-appimage}/bin/obsidian %U";
        icon = "obsidian";
        terminal = false;
        categories = [
          "Office"
          "Utility"
        ];
        # 官方 AppImage 的 desktop 文件里写的是 md.obsidian.Obsidian；
        # 这里按需求设为 obsidian，并通过 --class=obsidian 尽量对齐。
        mimeType = [
          "x-scheme-handler/obsidian"
          "text/markdown"
          "application/x-obsidian-canvas"
          "application/x-obsidian-base"
          "application/pdf"
        ];
        settings.StartupWMClass = "obsidian";
      };

      # obsidian:// 协议默认由本条目处理。
      xdg.mimeApps.defaultApplications = {
        "x-scheme-handler/obsidian" = "obsidian.desktop";
        # 可选：让 Obsidian 成为 .md 的默认打开方式，取消注释即可。
        # "text/markdown" = "obsidian.desktop";
      };
    };
}
