# 自定义包定义注册表。
# 每个 packages/*.nix 都是 callPackage 风格的包表达式（参数由 nixpkgs 自动提供）；
# 这里统一登记属性名，overlay 与 flake.packages 都从本文件派生，避免两处维护。
{ callPackage }:
{
  sddm-candy = callPackage ./sddm-candy.nix { };
  clashctl = callPackage ./clashctl.nix { };
  Bibata-Modern-Ice = callPackage ./Bibata-Modern-Ice.nix { };
  fcitx5-pinyin-moegirl = callPackage ./fcitx5-pinyin-moegirl.nix { };
  fcitx5-pinyin-zhwiki = callPackage ./fcitx5-pinyin-zhwiki.nix { };
  frpc-web = callPackage ./frpc-web.nix { };
  obsidian-appimage = callPackage ./obsidian-appimage.nix { };
}
