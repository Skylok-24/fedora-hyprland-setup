-- Start graphical-session.target so xdg-desktop-portal can run (Flatpak "Show in folder",
-- file pickers, screen sharing, Electron file dialogs). GNOME does this itself; Hyprland here doesn't.
hl.on("hyprland.start", function ()
    hl.exec_cmd("systemctl --user import-environment WAYLAND_DISPLAY DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE HYPRLAND_INSTANCE_SIGNATURE && systemctl --user start hyprland-session.target")
end)
