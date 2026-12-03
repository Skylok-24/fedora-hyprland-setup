-- Auto-mount USB drives / SD cards with notifications (GNOME does this itself)
hl.on("hyprland.start", function ()
    hl.exec_cmd("command -v udiskie && udiskie --automount --notify --smart-tray")
end)
