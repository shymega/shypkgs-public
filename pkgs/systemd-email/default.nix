{
  lib,
  systemd,
  writeShellApplication,
}:
writeShellApplication {
  name = "systemd-email";
  runtimeInputs = [systemd];
  text = builtins.readFile ./systemd-email.sh;

  meta = with lib; {
    description = "Email the status of a systemd unit, for use with OnFailure=";
    license = licenses.mit;
    maintainers = with maintainers; [shymega];
    mainProgram = "systemd-email";
    platforms = platforms.linux;
  };
}
