#!/usr/bin/env bash
# Switch power profile automatically:
#   charger plugged in  -> balanced
#   on battery          -> power-saver
# Runs as a systemd user service (power-profile-auto.service).

set -u

apply() {
    local on_battery profile
    on_battery=$(busctl get-property org.freedesktop.UPower /org/freedesktop/UPower \
        org.freedesktop.UPower OnBattery 2>/dev/null | awk '{print $2}')
    case "$on_battery" in
        true)  profile="power-saver" ;;
        false) profile="balanced" ;;
        *)     return ;;
    esac
    # Right after login (auto-login + lock screen) the session may not be
    # authorized yet ("Unauthorized"): retry for up to ~90 s instead of giving up,
    # otherwise the laptop can stay in Power Saver and feel laggy after boot.
    local i
    for i in $(seq 1 30); do
        if busctl set-property net.hadess.PowerProfiles /net/hadess/PowerProfiles \
            net.hadess.PowerProfiles ActiveProfile s "$profile" 2>/dev/null; then
            echo "OnBattery=$on_battery -> $profile${i:+ (attempt $i)}"
            return
        fi
        sleep 3
    done
    echo "could not set $profile after 30 attempts" >&2
}

apply

# React each time UPower reports the OnBattery property changing
gdbus monitor --system --dest org.freedesktop.UPower --object-path /org/freedesktop/UPower |
while read -r line; do
    if [[ "$line" == *"'OnBattery'"* ]]; then
        apply
    fi
done
