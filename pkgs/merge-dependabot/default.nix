{
  gh,
  lib,
  writeShellApplication,
}:
writeShellApplication {
  name = "merge-dependabot";
  runtimeInputs = [gh];
  text = builtins.readFile ./merge-dependabot.sh;

  meta = with lib; {
    description = "Approve and merge all open Dependabot PRs";
    license = licenses.mit;
    maintainers = with maintainers; [shymega];
    mainProgram = "merge-dependabot";
    platforms = platforms.unix;
  };
}
