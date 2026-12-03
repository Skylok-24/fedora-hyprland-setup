#!/usr/bin/env bash
# Toggle the laptop touchpad on/off (for the touchpad key) and show a notification.
# The touchpad is detected automatically; set TOUCHPAD=... to force a device name
# (see `hyprctl devices`).
DEVICE="${TOUCHPAD:-$(hyprctl devices -j | jq -r '[.mice[].name | select(test("touchpad"; "i"))][0] // empty')}"
STATE_FILE="${XDG_RUNTIME_DIR:-/tmp}/touchpad-disabled"

if [[ -z "$DEVICE" ]]; then
    notify-send -a "Touchpad" "No touchpad found"
    exit 1
fi

if [[ -f "$STATE_FILE" ]]; then
    hyprctl eval "hl.device({ name = \"$DEVICE\", enabled = true })" >/dev/null
    rm -f "$STATE_FILE"
    notify-send -a "Touchpad" -i input-touchpad "Touchpad on" -t 1500
else
    hyprctl eval "hl.device({ name = \"$DEVICE\", enabled = false })" >/dev/null
    touch "$STATE_FILE"
    notify-send -a "Touchpad" -i touchpad-disabled "Touchpad off" -t 1500
fi
