{
  lib,
  fetchFromGitHub,
  python3Packages,
  nix-update-script,
}:
python3Packages.buildPythonApplication (_finalAttrs: {
  pname = "matrix-sso-helper";
  version = "0.3.0-unstable-2023-07-23";
  pyproject = false;

  src = fetchFromGitHub {
    owner = "poljar";
    repo = "weechat-matrix";
    rev = "feae9fda26ea9de98da9cd6733980a203115537e";
    hash = "sha256-flv1XF0tZgu3qoMFfJZ2MzeHYI++t12nkq3jJkRiCQ0=";
  };

  dependencies = [python3Packages.aiohttp];

  # wrapPythonPrograms doesn't match `env -S python3 -u`.
  postPatch = ''
    substituteInPlace contrib/matrix_sso_helper.py \
      --replace-fail "env -S python3 -u" "env python3"
  '';

  makeWrapperArgs = ["--set" "PYTHONUNBUFFERED" "1"];

  # weechat-matrix looks for it as matrix_sso_helper.
  installPhase = ''
    install -Dm755 contrib/matrix_sso_helper.py $out/bin/matrix_sso_helper
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    $out/bin/matrix_sso_helper --help | grep -F 'SSO token'
  '';

  passthru.updateScript = nix-update-script {extraArgs = ["--flake" "--version=branch"];};

  meta = with lib; {
    description = "SSO login helper for weechat-matrix";
    homepage = "https://github.com/poljar/weechat-matrix";
    license = licenses.asl20;
    maintainers = with maintainers; [shymega];
    mainProgram = "matrix_sso_helper";
    platforms = platforms.unix;
  };
})
