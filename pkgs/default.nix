{
  pkgs ? inputs.nixpkgs.legacyPackages.x86_64-linux,
  inputs,
  lib ? inputs.nixpkgs.lib,
  ...
}:
{
  clustergit = pkgs.callPackage ./clustergit {};
  cmc = pkgs.callPackage ./cmc {};
  email-gitsync = pkgs.callPackage ./email-gitsync {};
  git-wip = pkgs.callPackage ./git-wip {};
  inwee = pkgs.callPackage ./inwee {};
  mutt2task = pkgs.callPackage ./mutt2task {};
}
// lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
  # arch-test = pkgs.callPackage ./arch-test {};
  bst-to-lorry = pkgs.callPackage ./bst-to-lorry {};
  displaylink = pkgs.callPackage ./displaylink {};
  dwl = pkgs.callPackage ./dwl {inherit inputs pkgs;};
  hyprland-cursor-lock = pkgs.callPackage ./hyprland-cursor-lock {};
  hyprscope = pkgs.callPackage ./hyprscope {};
  is-net-metered = pkgs.callPackage ./is-net-metered {};
  isync-exchange-patched = pkgs.callPackage ./isync-exchange-patched {};
  mct-t6 = pkgs.linuxPackages.callPackage ./mct-t6 {};
  ms9133 = pkgs.linuxPackages.callPackage ./ms9133 {};
  wl-screen-share = pkgs.callPackage ./wl-share-screen {};
  wl-screen-share-stop = pkgs.callPackage ./wl-share-screen-stop {};
  wm-menu = pkgs.callPackage ./wm-menu {};
}
