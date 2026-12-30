{
  lib,
  nh,
  writeShellApplication,
}:
# Nix comes from the user's $PATH.
writeShellApplication {
  name = "sync-nixos";
  runtimeInputs = [nh];
  # Carry on to the rebuild if cleaning or updating fails.
  bashOptions = [];
  text = builtins.readFile ./sync-nixos.sh;

  meta = with lib; {
    description = "Rebuild NixOS from the nixfigs flake";
    license = licenses.mit;
    maintainers = with maintainers; [shymega];
    mainProgram = "sync-nixos";
    platforms = platforms.linux;
  };
}
