{
  bluez,
  lib,
  pamixer,
  pulseaudio,
  rofi,
  writeShellApplication,
}:
writeShellApplication {
  name = "audio-chooser";
  runtimeInputs = [bluez pamixer pulseaudio rofi];
  text = builtins.readFile ./audio-chooser.sh;

  meta = with lib; {
    description = "Rofi menu to connect a paired Bluetooth audio device as a headset or output";
    license = licenses.mit;
    maintainers = with maintainers; [shymega];
    mainProgram = "audio-chooser";
    platforms = platforms.linux;
  };
}
