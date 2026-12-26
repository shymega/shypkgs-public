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
    version = "0-unstable-2026-12-14";
    pyproject = true;

    src = fetchFromGitLab {
      owner = "CodethinkLabs/lorry";
      repo = "bst-to-lorry";
      rev = "6ca7144a7b5960341dd4537c6c0584ca8783a586";
      hash = "sha256-+dEbkflINhRMLquVRtB+5Ua+yQybkXmyRx5ofNeMg7w=";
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
