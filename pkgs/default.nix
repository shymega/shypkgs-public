{
  pkgs ? inputs.nixpkgs.legacyPackages.x86_64-linux,
  inputs,
  lib ? inputs.nixpkgs.lib,
  ...
}:
{
  ansi-sh = pkgs.callPackage ./ansi-sh {};
  atuin-resync = pkgs.callPackage ./atuin-resync {};
  chathistorysync = pkgs.callPackage ./chathistorysync {};
  clustergit = pkgs.callPackage ./clustergit {};
  cmc = pkgs.callPackage ./cmc {};
  dockcross = pkgs.callPackage ./dockcross {};
  dwr = pkgs.callPackage ./dwr {};
  email-gitsync = pkgs.callPackage ./email-gitsync {};
  fix-mail-dates = pkgs.callPackage ./fix-mail-dates {};
  git-wip = pkgs.callPackage ./git-wip {};
  inwee = pkgs.callPackage ./inwee {};
  matrix-sso-helper = pkgs.callPackage ./matrix-sso-helper {};
  merge-dependabot = pkgs.callPackage ./merge-dependabot {};
  mutt2task = pkgs.callPackage ./mutt2task {};
  nix-search-fzf = pkgs.callPackage ./nix-search-fzf {};
  rail = pkgs.callPackage ./rail {};
  split-appended-dtb = pkgs.callPackage ./split-appended-dtb {};
}
// lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
  # arch-test = pkgs.callPackage ./arch-test {};
  audio-chooser = pkgs.callPackage ./audio-chooser {};
  bst-to-lorry = pkgs.callPackage ./bst-to-lorry {};
  displaylink = pkgs.callPackage ./displaylink {};
  dwl = pkgs.callPackage ./dwl {inherit inputs pkgs;};
  is-net-metered = pkgs.callPackage ./is-net-metered {};
  isync-exchange-patched = pkgs.callPackage ./isync-exchange-patched {};
  kanshi-wl-mirror = pkgs.callPackage ./kanshi-wl-mirror {
    map-to-output = pkgs.callPackage ./map-to-output {};
  };
  map-to-output = pkgs.callPackage ./map-to-output {};
  mct-t6 = pkgs.linuxPackages.callPackage ./mct-t6 {};
  misc-scripts = pkgs.callPackage ./misc-scripts {
    inwee = pkgs.callPackage ./inwee {};
  };
  ms9133 = pkgs.linuxPackages.callPackage ./ms9133 {};
  nm-scripts = pkgs.callPackage ./nm-scripts {};
  rofi-dmenu = pkgs.callPackage ./rofi-dmenu {};
  socks-proxy = pkgs.callPackage ./socks-proxy {
    nm-scripts = pkgs.callPackage ./nm-scripts {};
  };
  sync-nixfigs = pkgs.callPackage ./sync-nixfigs {};
  sync-nixos = pkgs.callPackage ./sync-nixos {};
  systemd-email = pkgs.callPackage ./systemd-email {};
  wl-screen-share = pkgs.callPackage ./wl-share-screen {};
  wl-screen-share-stop = pkgs.callPackage ./wl-share-screen-stop {};
  wm-menu = pkgs.callPackage ./wm-menu {};
}
