{
  gawk,
  gh,
  lib,
  writeShellApplication,
}:
writeShellApplication {
  name = "dwr";
  runtimeInputs = [gawk gh];
  text = builtins.readFile ./dwr.sh;

  meta = with lib; {
    description = "Cancel and delete all GitHub Actions runs of a repo";
    license = licenses.mit;
    maintainers = with maintainers; [shymega];
    mainProgram = "dwr";
    platforms = platforms.unix;
  };
}
