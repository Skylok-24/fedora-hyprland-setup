#!/usr/bin/env bash
# ASUS camera key: open the Camera app, or close it if it is already open.
if pgrep -x snapshot >/dev/null; then
    pkill -x snapshot
    notify-send -a "Camera" -i camera-web "Camera closed" -t 1500
else
    setsid -f snapshot >/dev/null 2>&1
    notify-send -a "Camera" -i camera-web "Camera opened" -t 1500
fi
