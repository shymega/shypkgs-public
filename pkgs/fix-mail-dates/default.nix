{
  lib,
  python3,
  stdenvNoCC,
}:
stdenvNoCC.mkDerivation {
  name = "fix-mail-dates";
  dontUnpack = true;
  buildInputs = [python3];

  installPhase = ''
    install -Dm755 ${./fix-mail-dates.py} $out/bin/fix-mail-dates
  '';

  meta = with lib; {
    description = "Repair wrong Date headers in Maildirs";
    license = licenses.mit;
    maintainers = with maintainers; [shymega];
    mainProgram = "fix-mail-dates";
    platforms = platforms.unix;
  };
}
