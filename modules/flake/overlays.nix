# 本地包派生（overlays/*.nix）统一从 flake.overlays.default 暴露。
# 消费方只需挂一次 overlay（见 modules/nixos/default.nix 的 nixpkgs.overlays），
# 之后直接使用 pkgs.<name>，不再写相对路径的 pkgs.callPackage。
{ ... }:
{
  flake.overlays.default = final: _prev: {
    sddm-candy = final.callPackage ../../overlays/sddm-candy.nix { };
    Bibata-Modern-Ice = final.callPackage ../../overlays/Bibata-Modern-Ice.nix { };
    fcitx5-pinyin-moegirl = final.callPackage ../../overlays/fcitx5-pinyin-moegirl.nix { };
    fcitx5-pinyin-zhwiki = final.callPackage ../../overlays/fcitx5-pinyin-zhwiki.nix { };
    frpc-web = final.callPackage ../../overlays/frpc-web.nix { };
  };
}
