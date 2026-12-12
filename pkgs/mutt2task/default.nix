{
  lib,
  mutt,
  fetchFromGitHub,
  python3Packages,
  nix-update-script,
}: let
  pname = "mutt2task";
  version = "unstable";
in
  with python3Packages;
    buildPythonApplication rec {
      inherit pname version;
      pyproject = false;
      src = fetchFromGitHub {
        owner = "artur-shaik";
        repo = "mutt2task";
        rev = "34d120f3d3e8f2153fbd7847335d474959dfa425";
        hash = "sha256-wP39LJmCt446XwOtGaE/CYXP8zBNnsGrXx1JjEytlLc=";
      };

      installPhase = "install -Dm755 ./mutt2task.py $out/bin/mutt2task";

      passthru.updateScript = nix-update-script {extraArgs = ["--flake" "--version=branch"];};

      meta = with lib; {
        maintainers = with maintainers; [shymega];
        mainProgram = pname;
        inherit (mutt.meta) platforms;
      };
    }
