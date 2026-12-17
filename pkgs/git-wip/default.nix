{
  lib,
  git,
  fetchFromGitHub,
  stdenv,
  wipPrefix ? null,
}: let
  inherit (stdenv) mkDerivation;
in
  mkDerivation (finalAttrs: {
    pname = "git-wip";
    version = "unstable";

    src = fetchFromGitHub {
      owner = "bartman";
      repo = finalAttrs.pname;
      rev = "33c8f946ca21432aa5e45f355b87b0d6c33ce734";
      hash = "sha256-Kq8yDVurV9D6gfNSReSRjjsbsZVpxBOU9rIiM5OKPV0=";
    };

    patchPhase = let
      inherit (lib.strings) removeSuffix;
    in
      lib.optionalString (wipPrefix != null)
      ''
        substituteInPlace git-wip --replace-fail \
          "WIP_PREFIX=refs/wip/" \
          "WIP_PREFIX=refs/${removeSuffix "/" wipPrefix}/wip/"
      '';

    installPhase = ''
      mkdir -p $out/bin
      install -m755 -t$out/bin git-wip
    '';

    # Pinned to the shell-script version; upstream rewrote git-wip in C++
    # (v0.4), which we don't want, so there is no updateScript.
    meta = with lib; {
      maintainers = with maintainers; [shymega];
      mainProgram = finalAttrs.pname;
      inherit (git.meta) platforms;
    };
  })
