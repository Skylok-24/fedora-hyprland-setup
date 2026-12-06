# fedora-hyprland-setup

Make **Hyprland + [end4-pC](https://github.com/pctrade/end4-pC)** (a fork of end-4's
[illogical-impulse](https://github.com/end-4/dots-hyprland)) a smooth daily driver on
**Fedora Workstation** — keeping GNOME installed as a fallback.

Everything here was found and fixed on a real Fedora 44 laptop (AMD Ryzen / Radeon,
ASUS VivoBook). One script applies it all; it asks before every step, backs up what it
edits, and can be run again safely.

```bash
git clone https://github.com/Skylok-24/fedora-hyprland-setup
cd fedora-hyprland-setup
./install.sh --dry-run   # see what it would do
./install.sh             # do it (asks before each step)
```

## Screenshots

![Desktop with the floating bar, Prayer Times and GitHub contributions widgets](docs/screenshots/desktop.jpg)

**Auto-arrange:** change the wallpaper and the widgets move to its calm areas — and recolor to match.

![The same widgets placed differently on two wallpapers](docs/screenshots/auto-arrange.jpg)

| Prayer Times (offline) | GitHub contributions |
|:---:|:---:|
| ![Prayer Times widget](docs/screenshots/prayer-widget.png) | ![GitHub contributions widget](docs/screenshots/github-widget.png) |

Floating bar with battery, keyboard layout and power-mode button:

![Top bar](docs/screenshots/bar.png)

---

## What it fixes

| Problem on Fedora + Hyprland | Fix |
|---|---|
| **File pickers, Flatpak "Show in folder", screen sharing don't work** — `xdg-desktop-portal` never starts because `graphical-session.target` isn't active (GNOME starts it, Hyprland doesn't) | A small `hyprland-session.target` started at login |
| **~1.2 s freeze + black flash when Brave / Chrome / VS Code / Electron apps go fullscreen** (AMD GPU, native Wayland, OpenGL) | XWayland for Brave, Chrome, VS Code and every Electron app found: native apps (detected next to `chrome_crashpad_handler`, e.g. Postman, Claude Desktop) get `--ozone-platform=x11` in user copies of their launchers; Flatpak Electron apps (Notion, Discord, Slack…) get a `flatpak override` (`XDG_SESSION_TYPE=x11`, X11 socket), since Notion forces Wayland on its own otherwise. (Vulkan — `--use-angle=vulkan` — also avoids the freeze, but in daily use Brave's GPU process crashed and fell back to CPU rendering: high CPU, heat, system-wide lag.) XWayland apps ignore GNOME's text scaling, so `Xft.dpi` is set from it at login (`xwayland-dpi.sh`) to keep their text the same size; Brave/Chrome ignore that too and get `--force-device-scale-factor` with the same value. |
| **Videos decoded on the CPU** — Fedora's Mesa has no H.264/HEVC VA-API decoding | `mesa-va-drivers-freeworld` from RPM Fusion + GPU decoding flags for Brave/Chrome |
| **VS Code asks for "weaker encryption"** — it can't detect the keyring under Hyprland | `"password-store": "gnome-libsecret"` in `~/.vscode/argv.json` (also set for Brave/Chrome) |
| **USB drives don't mount automatically** | `udiskie` at login |
| **Shell equalizer / EasyEffects toggle do nothing** | installs `easyeffects` |
| **Laptop stays in Power Saver when plugged in** | user service: Balanced on charger, Power Saver on battery (uses Fedora's power-profiles / tuned-ppd, works in GNOME too). Skipped on desktop PCs |
| **Keyboard goes back to US after every reboot** (red *Invalid keyboard layout* bar) — end4-pC rewrites the layout from its own setting each time it starts | uses your GNOME layouts (e.g. French + Arabic AZERTY) in end4-pC's setting, variants in `custom/general.lua`; Alt+Shift switches |
| **Two passwords at boot** (GDM, then the Hyprland lock) | optional: GDM auto-login + end4-pC locks immediately; your lock password also unlocks the keyring |
| Bar: no battery, no keyboard layout, no power-mode button; "update" uses `pacman` | sensible end4-pC defaults for Fedora (battery only on laptops — on a desktop it shows a red "0") |
| Window animations feel slow | 0.3 s → 0.15 s |
| ASUS laptop keys (touchpad / camera / MyASUS) do nothing | optional key bindings (auto-detected on ASUS) |
| No quick way to stop charging at 80% (battery health) | **click the battery icon in the bar** to switch between an 80% charge limit and full 100% (uses UPower's charge threshold — no root, shared with GNOME's "Preserve Battery Health"; only on laptops whose firmware supports it) |

## New widgets for end4-pC

Installed as a patch on top of end4-pC (`end4-pC/widgets-and-auto-arrange.patch`).
Add desktop widgets with **right-click on the desktop → Widgets**; add bar widgets in
**Settings → Bar** (Super+Esc). Re-running `install.sh` upgrades an older version of the patch.

- **GitHub contributions** — your contribution heatmap (last 22 weeks), yearly total,
  current & best streak, hover a day for its count. Reads GitHub's *public* calendar:
  no token. Set your username in `~/.config/illogical-impulse/config.json` →
  `background.widgets.github.username`.
- **Prayer Times** — calculated **offline** on your computer (your location never
  leaves it): next prayer with a live countdown, all six times with Arabic names,
  a notification at each prayer. Defaults to Makkah — set `city`, `latitude`,
  `longitude` under `background.widgets.prayer`. Method angles and per-prayer minute
  `offsets` are configurable to match your local mosque.
- **Prayer Times in the bar** ("Prayer Times" in Settings → Bar) — next prayer and a
  countdown next to the clock (highlighted in the last 15 minutes); hover for all of
  today's times. Same offline data and settings as the desktop widget, so you can use
  either or both; notifications keep working with just the bar widget.
- **Charge-limit button** — the bar's battery icon toggles the 80% limit; its hover
  popup shows the current mode.
- **Auto-arrange** — when you change the wallpaper, all widgets move onto the calmest
  parts of the image (away from people/subjects), without overlapping each other or the
  bar. Also on **Ctrl+Super+W**. Turn off with `background.widgets.autoArrange: false`.
- **Pinterest wallpapers** — a "Pinterest" source in the wallpaper selector (Ctrl+Super+T).
  Type a board link once (`pinterest.com/name/board`) and it's saved
  (`wallpaperSelector.pinterestBoards`); then type words to search the titles and
  descriptions of all saved boards. Uses Pinterest's public board RSS feeds (no login, no
  scraping), so it shows each board's latest 25 pins; only landscape images ≥ 1200 px wide,
  at the largest size Pinterest serves. Free-text search of all of Pinterest isn't possible.
- **Wallhaven search fix** — keyword searches now look in the General **and Anime**
  categories (end4-pC only searched General: "one piece" found 14 wallpapers instead of 525).

## Requirements

1. **Fedora Workstation** (tested on 44).
2. **Hyprland + illogical-impulse**, installed with end-4's installer:
   ```bash
   git clone https://github.com/end-4/dots-hyprland && cd dots-hyprland && ./setup install
   ```
   If it stops with *"Status code: OUTDATED"*, compare the two commit lists it links to. When the
   only newer `dist-arch` changes are Arch package bumps (as with the Quickshell version bumps in
   late 2026), run `./setup install --ignore-outdate`.
3. **end4-pC** in `~/.config/quickshell/end4-pC`, cloned **after** step 2 (end-4's installer
   replaces `~/.config/quickshell` and deletes anything else in it), set as the shell
   (see the [end4-pC README](https://github.com/pctrade/end4-pC#-installation)).
4. **RPM Fusion** enabled for the video driver: https://rpmfusion.org/Configuration

## What the installer touches

- `~/.config/hypr/hyprland/shellOverrides/main.lua` — only the `kb_layout` line, and only if you
  accept the keyboard step (end4-pC manages this file and writes the same value)
- `~/.config/hypr/custom/*.lua` — only *adds* blocks between
  `-- >>> fedora-hyprland-setup: …` markers (delete a block to undo it)
- `~/.config/systemd/user/` — `hyprland-session.target`, `power-profile-auto.service`
- `~/.local/bin/power-profile-auto.sh`
- `~/.local/share/applications/` — user copies of Brave / Chrome / VS Code / Excalidraw
  launchers with extra flags (delete them to go back to the originals)
- `~/.vscode/argv.json`, `~/.config/illogical-impulse/config.json` — backed up first
  (`*.bak-<date>`)
- `~/.config/quickshell/end4-pC` — the widget patch (`git apply`)
- with `sudo`: `dnf` packages, and (only if you choose it) `/etc/gdm/custom.conf`

## Tips

- If an Electron app installed later freezes on fullscreen, run `./install.sh` again (it only adds what's missing), or start it with `--ozone-platform=x11`. For a Flatpak app:
  ```bash
  flatpak override --user --env=XDG_SESSION_TYPE=x11 --env=ELECTRON_OZONE_PLATFORM_HINT=x11 --nosocket=fallback-x11 --socket=x11 <app.id>
  ```
  Undo with `flatpak override --user --reset <app.id>`. Check with `hyprctl clients` — the app should show `xwayland: 1`.
- If a Chromium browser suddenly makes the whole system slow and hot, check whether its GPU
  process gave up: `ps -eo args | grep -- '--type=gpu-process'` showing
  `--gpu-recent-crash-count=N` or `--use-gl=disabled` means it now renders on the CPU.
  Fully close and reopen the browser (and avoid `--use-angle=vulkan`).
- Don't remove GNOME: Hyprland uses some of its parts (keyring, portal, Nautilus), and it's
  your fallback if an update breaks Hyprland. It costs nothing while you're in Hyprland.

## Credits

- [end-4/dots-hyprland](https://github.com/end-4/dots-hyprland) (illogical-impulse)
- [pctrade/end4-pC](https://github.com/pctrade/end4-pC)
- Prayer-time math follows the public [PrayTimes.org](http://praytimes.org) method.
- Wallpapers in the screenshots: "Sheet" and "Glass Chip" from
  [GNOME Backgrounds](https://gitlab.gnome.org/GNOME/gnome-backgrounds), CC BY-SA 3.0.

## License

GPL-3.0 — the widget patch is derived from end4-pC, which is GPL-3.0. See [LICENSE](LICENSE).
