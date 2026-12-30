{
  gawk,
  gnugrep,
  gnused,
  lib,
  networkmanager,
  symlinkJoin,
  writeShellApplication,
}: let
  script = name: text:
    writeShellApplication {
      inherit name text;
      runtimeInputs = [gawk gnugrep gnused networkmanager];
    };
in
  symlinkJoin {
    name = "nm-scripts";
    paths = [
      (script "current-dhcp-dns" ''
        grep nameserver /run/NetworkManager/no-stub-resolv.conf
      '')

      # Wi-Fi SSID, or ethernet.online. Fails if neither is connected.
      (script "net-name" ''
        uuid=$(nmcli -t -f UUID,TYPE connection show --active \
          | awk -F: '$2 == "802-11-wireless" && !seen++ { print $1 }')

        if [[ -n $uuid ]]; then
          nmcli -e no -g 802-11-wireless.ssid connection show "$uuid"
        else
          nmcli -t -f TYPE,STATE device status | grep -qxF ethernet:connected
          echo "ethernet.online"
        fi
      '')

      # Active connections, except for loopback, bridges (Docker's too) and VMware.
      (script "net-profile-name" ''
        nmcli -e no -t -f TYPE,NAME connection show --active \
          | sed -E '/^(bridge|loopback):|^[^:]*:vmnet/d; s/^[^:]*://'
      '')

      # UUID:STATE of the active Wi-Fi, Bluetooth and mobile connections.
      (script "nm-get-conns" ''
        nmcli -t -f UUID,STATE,TYPE connection show --active \
          | awk -F: '$3 ~ /^(802-11-wireless|bluetooth|gsm|cdma)$/ { print $1 ":" $2 }'
      '')
    ];

    meta = with lib; {
      description = "Small scripts to query NetworkManager";
      license = licenses.mit;
      maintainers = with maintainers; [shymega];
      platforms = platforms.linux;
    };
  }
