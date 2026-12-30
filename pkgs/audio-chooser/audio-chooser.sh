# Pick a paired Bluetooth audio device and profile, connect it, and unmute.

labels=("Disable Bluetooth")
macs=("")
profiles=("")

bluetoothctl power on >/dev/null || true

while read -r _ mac name; do
  bluetoothctl info "$mac" </dev/null | grep "UUID: Audio Sink" >/dev/null || continue
  labels+=("$name (headset)" "$name (output-only)")
  macs+=("$mac" "$mac")
  profiles+=(headset-head-unit a2dp-sink)
done < <(bluetoothctl devices Paired)

# By index, as two devices can share a name.
choice=$(printf '%s\n' "${labels[@]}" | rofi -dmenu -no-custom -format i -p "Select Audio Setup")

if [[ $choice -eq 0 ]]; then
  bluetoothctl power off
else
  mac=${macs[choice]}
  card="bluez_card.${mac//:/_}"

  echo "Setting up ${labels[choice]}"
  bluetoothctl connect "$mac" || true

  # The card appears shortly after the device connects.
  for _ in {1..10}; do
    pactl set-card-profile "$card" "${profiles[choice]}" 2>/dev/null && break
    sleep 0.5
  done
fi

pactl list short sinks | cut -f1 | while read -r sink; do
  pamixer --unmute --sink "$sink" || true
done

pactl list short sources | cut -f1 | while read -r source; do
  pamixer --unmute --source "$source" || true
done
