#!/bin/bash
# XWayland apps (Brave, VS Code, Electron apps run with --ozone-platform=x11) ignore
# GNOME's text-scaling-factor and read Xft.dpi instead. Keep them the same size
# as native Wayland apps: Xft.dpi = 96 x text-scaling-factor.
f=$(gsettings get org.gnome.desktop.interface text-scaling-factor 2>/dev/null || echo 1)
dpi=$(awk -v f="$f" 'BEGIN{printf "%d", 96*f + 0.5}')
echo "Xft.dpi: $dpi" | xrdb -merge
echo "Xft.dpi set to $dpi (text-scaling-factor $f)"
