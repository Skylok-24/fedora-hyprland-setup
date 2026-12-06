-- XWayland apps: same text size as Wayland apps (Xft.dpi from GNOME's text scaling)
hl.on("hyprland.start", function ()
    hl.exec_cmd("~/.local/bin/xwayland-dpi.sh")
end)
