{
  lib,
  mutt,
  fetchFromGitHub,
  python3Packages,
  nix-update-script,
}: let
  pname = "mutt2task";
  version = "0-unstable-2026-05-24";
in
  with python3Packages;
    buildPythonApplication rec {
      inherit pname version;
      pyproject = false;
      src = fetchFromGitHub {
        owner = "artur-shaik";
        repo = "mutt2task";
        rev = "7acdc487a92d0f0c1d9721b9e0b263936603c1cd";
        hash = "sha256-E8vvGsphkjtVhKT8w9HRGTsA2/xtKfzz5+v2D62g4JU=";
      };

      installPhase = "install -Dm755 ./mutt2task.py $out/bin/mutt2task";

      passthru.updateScript = nix-update-script {extraArgs = ["--flake" "--version=branch"];};

      meta = with lib; {
        maintainers = with maintainers; [shymega];
        mainProgram = pname;
        inherit (mutt.meta) platforms;
      };
    }
