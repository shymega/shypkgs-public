{
  brightnessctl,
  curl,
  inwee,
  lib,
  symlinkJoin,
  systemd,
  writeShellApplication,
  writers,
}: let
  script = name: runtimeInputs: text: writeShellApplication {inherit name runtimeInputs text;};
  flatpak-list-active = script "flatpak-list-active" [] ''
    flatpak ps | awk '{ print $3 }' | uniq
  '';
in
  # Docker and Flatpak come from the user's $PATH.
  symlinkJoin {
    name = "misc-scripts";
    paths = [
      flatpak-list-active

      (script "clear_weechat.sh" [inwee] ''
        for cmd in "/input hotlist_clear" /clear_highmon /clear_server_buffer; do
          echo "$cmd" | inwee
        done
      '')

      (script "current-tz" [curl] ''
        curl -fsS -w '\n' https://ipapi.co/timezone
      '')

      (script "dockip" [] ''
        docker inspect -f \
          "{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}" \
          "''${1:?usage: dockip <container>}"
      '')

      (script "flatpak-kill-all" [flatpak-list-active] ''
        flatpak-list-active | xargs -r -I% flatpak kill "%"
      '')

      (script "git-ignore" [curl] ''
        curl -Ls "https://www.gitignore.io/api/''${1:?usage: git-ignore <name>[,<name>...]}"
      '')

      (script "my-brightness" [brightnessctl] ''
        brightnessctl --quiet set "''${1:-56}%"
      '')

      (script "systemd-log" [systemd] ''
        usage="usage: systemd-log <identifier> <message> <priority>"
        echo "''${2:?$usage}" | systemd-cat --identifier="$1" --priority="''${3:?$usage}"
      '')

      (writers.writePython3Bin "pingen" {} ''
        from secrets import choice
        from sys import argv

        LENGTH = int(argv[1])

        # secrets uses the kernel's random number generator.
        print("".join(choice("1234567890") for _ in range(LENGTH)))
      '')
    ];

    meta = with lib; {
      description = "Small scripts for Docker, Flatpak, WeeChat, brightness and more";
      license = licenses.mit;
      maintainers = with maintainers; [shymega];
      platforms = platforms.linux;
    };
  }
