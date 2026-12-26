{
  lib,
  fetchFromGitLab,
  python3Packages,
  buildstream,
  nix-update-script,
}: let
  inherit (python3Packages) buildPythonApplication;
in
  buildPythonApplication (finalAttrs: {
    pname = "bst-to-lorry";
    version = "1.0.0";
    pyproject = true;

    src = fetchFromGitLab {
      owner = "CodethinkLabs/lorry";
      repo = "bst-to-lorry";
      rev = "ae669801844572133557f882c885a12b366daca8";
      hash = "sha256-0Lldxz3aZ7BEY1yLDP5jUIxmP+h7CI23FSNHfN2o6HA=";
    };

    # The updateScript sets a non-PEP 440 version (0-unstable-YYYY-MM-DD).
    env.SETUPTOOLS_SCM_PRETEND_VERSION = "1.0.0";

    build-system = with python3Packages; [
      setuptools
      setuptools-scm
    ];

    propagatedBuildInputs = [
      buildstream
      python3Packages.pyyaml
    ];

    passthru.updateScript = nix-update-script {extraArgs = ["--flake" "--version=branch"];};

    meta = {
      maintainers = with lib.maintainers; [shymega];
      inherit (buildstream.meta) platforms;
      mainProgram = finalAttrs.pname;
    };
  })
