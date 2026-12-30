{
  direnv,
  gh,
  git,
  jq,
  lib,
  openssh,
  rsync,
  writeShellApplication,
}:
# Nix comes from the user's $PATH.
writeShellApplication {
  name = "sync-nixfigs";
  runtimeInputs = [direnv gh git jq openssh rsync];
  # One repo or host failing must not stop the rest.
  bashOptions = [];
  text = builtins.readFile ./sync-nixfigs.sh;

  meta = with lib; {
    description = "Update, push and mirror all of the nixfigs repos";
    license = licenses.mit;
    maintainers = with maintainers; [shymega];
    mainProgram = "sync-nixfigs";
    platforms = platforms.linux;
  };
}
