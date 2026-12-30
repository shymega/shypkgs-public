{
  bash,
  lib,
  stdenvNoCC,
}:
stdenvNoCC.mkDerivation {
  name = "atuin-resync";
  dontUnpack = true;
  buildInputs = [bash];

  installPhase = ''
    install -Dm755 ${./atuin-resync.sh} $out/bin/atuin-resync.sh
  '';

  meta = with lib; {
    description = "Purge undecryptable Atuin records and resync every host from one primary";
    license = licenses.mit;
    maintainers = with maintainers; [shymega];
    mainProgram = "atuin-resync.sh";
    platforms = platforms.unix;
  };
}
