{
  jq,
  lib,
  wlr-randr,
  writeShellApplication,
}:
writeShellApplication {
  name = "map-to-output";
  runtimeInputs = [jq wlr-randr];
  text = builtins.readFile ./map-to-output.sh;

  meta = with lib; {
    description = "Find a monitor's output name from its make, model and serial";
    license = licenses.mit;
    maintainers = with maintainers; [shymega];
    mainProgram = "map-to-output";
    platforms = platforms.linux;
  };
}
