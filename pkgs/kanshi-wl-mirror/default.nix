{
  lib,
  map-to-output,
  wl-mirror,
  writeShellApplication,
}:
writeShellApplication {
  name = "kanshi-wl-mirror";
  runtimeInputs = [map-to-output wl-mirror];
  text = ''
    # Usage: kanshi-wl-mirror <source monitor> <target monitor>
    source_output=$(map-to-output "$1")
    target_output=$(map-to-output "$2")

    exec wl-present mirror "$source_output" --fullscreen-output "$target_output" --fullscreen
  '';

  meta = with lib; {
    description = "Mirror one monitor to another, for use in Kanshi profiles";
    license = licenses.mit;
    maintainers = with maintainers; [shymega];
    mainProgram = "kanshi-wl-mirror";
    platforms = platforms.linux;
  };
}
