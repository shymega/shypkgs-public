{
  lib,
  fetchFromGitHub,
  stdenv,
  nix-update-script,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "inwee";
  version = "0.2.0";

  src = fetchFromGitHub {
    owner = "susam";
    repo = finalAttrs.pname;
    tag = finalAttrs.version;
    hash = "sha256-4v1Fj80gYg4CPWuvF/uPqkodMduK7puAGU1yjrnsyq4=";
  };

  # WeeChat >= 3.2 creates its FIFO in the XDG runtime directory.
  patches = [./xdg-runtime-dir.patch];

  dontBuild = true;

  installPhase = ''
    install -Dm755 -t $out/bin inwee
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    $out/bin/inwee --version | grep -F 'inwee ${finalAttrs.version}'

    export XDG_RUNTIME_DIR=$(mktemp -d)
    mkdir $XDG_RUNTIME_DIR/weechat
    mkfifo $XDG_RUNTIME_DIR/weechat/weechat_fifo_1
    echo '/help' | timeout 10 $out/bin/inwee &
    [ "$(timeout 10 cat $XDG_RUNTIME_DIR/weechat/weechat_fifo_1)" = '*/help' ]
    wait
  '';

  passthru.updateScript = nix-update-script {extraArgs = ["--flake"];};

  meta = with lib; {
    description = "Send commands and messages to WeeChat via its FIFO pipe";
    homepage = "https://github.com/susam/inwee";
    license = licenses.mit;
    maintainers = with maintainers; [shymega];
    mainProgram = finalAttrs.pname;
    platforms = platforms.unix;
  };
})
