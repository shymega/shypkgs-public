{
  lib,
  rofi,
  writeShellApplication,
}:
# Not called dmenu, which would replace the one in Nixpkgs in the overlay.
writeShellApplication {
  name = "dmenu";
  runtimeInputs = [rofi];
  text = "exec rofi -dmenu";

  meta = with lib; {
    description = "Rofi in place of dmenu; ignores dmenu's options";
    license = licenses.mit;
    maintainers = with maintainers; [shymega];
    mainProgram = "dmenu";
    platforms = platforms.linux;
  };
}
