# Print the output name (e.g. DP-1) of the monitor "<make> <model> <serial>".
# Works on any compositor with wlr-output-management, such as Hyprland or Sway.

wlr-randr --json | jq -er --arg monitor "${1:?usage: map-to-output '<make> <model> <serial>'}" '
  first(.[]
    | .name as $name
    | select(([.make, .model, .serial] | map(. // "Unknown") | join(" ")) == $monitor
        or (.description // "" | rtrimstr(" (\($name))")) == $monitor)
    | $name)'
