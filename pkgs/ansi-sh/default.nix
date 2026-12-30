{
  lib,
  fetchFromGitHub,
  stdenv,
  nix-update-script,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "ansi-sh";
  version = "4.2.0";

  src = fetchFromGitHub {
    owner = "fidian";
    repo = "ansi";
    tag = finalAttrs.version;
    hash = "sha256-Hz7unA65eF3VQMbALP4em/67/k4bIqwKCqauzH6aU8Y=";
  };

  dontBuild = true;

  installPhase = ''
    install -Dm755 -t $out/bin ansi
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    export ANSI_FORCE_SUPPORT=1
    [ "$($out/bin/ansi --no-newline --red test)" = "$(printf '\033[31mtest\033[39m')" ]
  '';

  passthru.updateScript = nix-update-script {extraArgs = ["--flake"];};

  meta = with lib; {
    description = "ANSI escape codes in pure bash";
    homepage = "https://github.com/fidian/ansi";
    license = licenses.mitAdvertising;
    maintainers = with maintainers; [shymega];
    mainProgram = "ansi";
    platforms = platforms.unix;
  };
})
