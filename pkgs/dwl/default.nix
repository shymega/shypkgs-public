{
  pkgs,
  patches ? [
    ./dwl-patches/attachbottom.patch
  ],
  cmd ? {
    terminal = with pkgs; with lib; getExe alacritty;
    menu = with pkgs; with lib; getExe (callPackage ../wm-menu {});
  },
  ...
}:
(pkgs.dwl.override {
  enableXWayland = true;
  configH = ./config.h;
})
.overrideAttrs
(finalAttrs: prevAttrs: {
  version = "0.9";
  src = pkgs.fetchFromGitea {
    domain = "codeberg.org";
    owner = "dwl";
    repo = "dwl";
    tag = "v${finalAttrs.version}";
    hash = "sha256-PYBOi/A9n1611XBEaZW9PolSfjwe1KWoI2VbVrS2s0Q=";
  };
  buildInputs =
    prevAttrs.buildInputs or [];
  patches = (prevAttrs.patches or []) ++ patches;
  passthru =
    (prevAttrs.passthru or {})
    // {
      updateScript = pkgs.nix-update-script {extraArgs = ["--flake"];};
    };
  postPatch = let
    configFile = ./config.def.h;
  in ''
    cp ${configFile} config.def.h
    substituteInPlace ./config.def.h --replace "@TERM@" "${cmd.terminal}"
    substituteInPlace ./config.def.h --replace "@MENU@" "${cmd.menu}"
  '';
})
