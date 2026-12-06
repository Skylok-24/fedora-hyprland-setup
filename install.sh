#!/usr/bin/env bash
# fedora-hyprland-setup — make Hyprland + end4-pC a smooth daily driver on Fedora.
#
#   ./install.sh            interactive: asks before every step
#   ./install.sh --yes      accept the recommended answer for every step
#   ./install.sh --dry-run  only print what would be done
#
# Safe to run more than once: every change is checked first and wrapped in
# markers, and files are backed up before they are edited.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HYPR_CUSTOM="$HOME/.config/hypr/custom"
SHELL_DIR="$HOME/.config/quickshell/end4-pC"
II_CONFIG="$HOME/.config/illogical-impulse/config.json"
APPS_DIR="$HOME/.local/share/applications"
STAMP="$(date +%Y%m%d-%H%M%S)"

YES=0
DRY=0
for arg in "$@"; do
    case "$arg" in
        -y|--yes) YES=1 ;;
        -n|--dry-run) DRY=1 ;;
        -h|--help) sed -n '2,10p' "$0"; exit 0 ;;
        *) echo "Unknown option: $arg"; exit 1 ;;
    esac
done

# ── helpers ────────────────────────────────────────────────────────────────
bold() { printf '\033[1m%s\033[0m\n' "$*"; }
info() { printf '  \033[36m•\033[0m %s\n' "$*"; }
ok()   { printf '  \033[32m✓\033[0m %s\n' "$*"; }
warn() { printf '  \033[33m!\033[0m %s\n' "$*"; }
run()  { if (( DRY )); then printf '  \033[2m[dry-run] %s\033[0m\n' "$*"; else "$@"; fi; }

# ask "question" default(y|n)
ask() {
    local q=$1 def=${2:-y} reply
    if (( YES )); then [[ $def == y ]]; return; fi
    if [[ $def == y ]]; then read -r -p "  → $q [Y/n] " reply; reply=${reply:-y}
    else read -r -p "  → $q [y/N] " reply; reply=${reply:-n}; fi
    [[ $reply =~ ^[Yy] ]]
}

backup() { [[ -e $1 ]] && run cp -a "$1" "$1.bak-$STAMP" || true; }

# Laptop or desktop? (battery indicator / power-mode switching only make sense with a battery)
has_battery() { grep -qx Battery /sys/class/power_supply/*/type 2>/dev/null; }

# Keyboard layouts set in GNOME (or localectl), printed as "layouts|variants", e.g. "fr,ara|azerty,azerty"
detect_keyboard() {
    local src
    src=$(gsettings get org.gnome.desktop.input-sources sources 2>/dev/null || true)
    python3 -I - "$src" <<'PY'
import re, subprocess, sys
layouts, variants = [], []
for source in re.findall(r"\('xkb', '([^']+)'\)", sys.argv[1]):
    layout, _, variant = source.partition("+")
    layouts.append(layout); variants.append(variant)
if not layouts:
    out = subprocess.run(["localectl", "status"], capture_output=True, text=True).stdout
    m = re.search(r"X11 Layout: (\S+)", out)
    if m:
        layouts = m.group(1).split(",")
        v = re.search(r"X11 Variant: (\S+)", out)
        variants = v.group(1).split(",") if v else []
        variants += [""] * (len(layouts) - len(variants))
if layouts:
    print(",".join(layouts) + "|" + ",".join(variants))
PY
}

# Current keyboard layout in end4-pC's settings (empty if not set yet)
ii_kb_layout() {
    [[ -f $II_CONFIG ]] || return 0
    python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1])).get("hyprland",{}).get("input",{}).get("kbLayout",""))' "$II_CONFIG"
}

# add_snippet <target file> <name> <snippet file>: append once, between markers
add_snippet() {
    local target=$1 name=$2 src=$3
    local begin="-- >>> fedora-hyprland-setup: $name" end="-- <<< fedora-hyprland-setup: $name"
    if [[ -f $target ]] && grep -qF -- "$begin" "$target"; then ok "$name already in $(basename "$target")"; return; fi
    run mkdir -p "$(dirname "$target")"
    if (( DRY )); then info "[dry-run] would add '$name' to $target"; return; fi
    { echo; echo "$begin"; cat "$src"; echo "$end"; } >> "$target"
    ok "added '$name' to $target"
}

# patch_desktop <desktop file name> <flags>: user copy of a launcher with extra flags
patch_desktop() {
    local name=$1 flags=$2 src=""
    for d in /usr/share/applications /var/lib/flatpak/exports/share/applications; do
        [[ -f $d/$name ]] && src=$d/$name && break
    done
    [[ -z $src ]] && return 1
    if [[ -f $APPS_DIR/$name ]] && grep -qF -- "$flags" "$APPS_DIR/$name"; then ok "$name already patched"; return 0; fi
    run mkdir -p "$APPS_DIR"
    if (( DRY )); then info "[dry-run] would add '$flags' to $name"; return 0; fi
    # Insert the flags before the %U/%F field code (or at the end) on every Exec= line.
    # Works for native launchers and for "flatpak run ... app.id" alike.
    awk -v f="$flags" '/^Exec=/{ if (match($0, / %[UuFf]/)) print substr($0,1,RSTART-1) " " f substr($0,RSTART); else print $0 " " f; next } { print }' "$src" > "$APPS_DIR/$name"
    ok "patched $name"
}

# Edit end4-pC's JSON config with Python (keeps everything else untouched)
ii_config() {
    [[ -f $II_CONFIG ]] || { warn "end4-pC config not found yet (start the shell once)"; return 1; }
    (( DRY )) && { info "[dry-run] would update $II_CONFIG: $1"; return 0; }
    backup "$II_CONFIG"
    python3 -I - "$II_CONFIG" "$1" <<'PY'
import glob, json, sys
path, what = sys.argv[1], sys.argv[2]
d = json.load(open(path))
has_battery = any(open(f).read().strip() == "Battery" for f in glob.glob("/sys/class/power_supply/*/type"))
def ensure(o, *keys):
    for k in keys: o = o.setdefault(k, {})
    return o
if what == "tweaks":
    ensure(d, "apps")["update"] = "kitty -1 --hold=yes fish -i -c 'sudo dnf upgrade --refresh'"
    ensure(d, "background")["hideWhenFullscreen"] = False
    ensure(d, "bar", "utilButtons")["showPerformanceProfileToggle"] = True
    right = ensure(d, "bar", "layouts").setdefault("rightLayout", ["sysTray", "utilButtons", "systemIcons", "powerButton"])
    wanted = (("batteryIndicator", "powerButton"),) if has_battery else ()
    wanted += (("hyprlandXkbIndicator", "batteryIndicator" if has_battery else "powerButton"),)
    for key, before in wanted:
        if key not in right:
            right.insert(right.index(before) if before in right else len(right), key)
    if not has_battery and "batteryIndicator" in right:
        right.remove("batteryIndicator")   # desktop PC: it would show a red "0"
elif what.startswith("kblayout="):
    ensure(d, "hyprland", "input")["kbLayout"] = what.split("=", 1)[1]
elif what == "lock-on-startup":
    ensure(d, "lock")["launchOnStartup"] = True
json.dump(d, open(path, "w"), indent=2, ensure_ascii=False)
PY
    ok "updated end4-pC settings ($1)"
}

# ── checks ─────────────────────────────────────────────────────────────────
bold "fedora-hyprland-setup"
(( DRY )) && warn "dry-run: nothing will be changed"
grep -qi fedora /etc/os-release || { warn "This was made for Fedora. Continue at your own risk."; ask "Continue anyway?" n || exit 1; }
command -v Hyprland >/dev/null || { warn "Hyprland not found. Install illogical-impulse first (see README)."; exit 1; }
[[ -d $SHELL_DIR ]] || warn "end4-pC not found at $SHELL_DIR (widget step will be skipped)."
echo

# ── 1. packages ────────────────────────────────────────────────────────────
bold "1. Packages: GPU video decoding, equalizer, USB auto-mount"
info "mesa-va-drivers-freeworld (RPM Fusion): hardware H.264/HEVC/VP9 decoding on AMD/Intel"
info "easyeffects: needed by the shell's equalizer · udiskie: auto-mounts USB drives"
if ask "Install them (needs sudo)?" y; then
    if ! rpm -q rpmfusion-free-release >/dev/null 2>&1; then
        warn "RPM Fusion is not enabled; skipping mesa-va-drivers-freeworld."
        warn "Enable it: https://rpmfusion.org/Configuration — then run this again."
        run sudo dnf install -y libva-utils easyeffects udiskie
    elif rpm -q mesa-va-drivers >/dev/null 2>&1; then
        run sudo dnf swap -y mesa-va-drivers mesa-va-drivers-freeworld
        run sudo dnf install -y libva-utils easyeffects udiskie
    else
        run sudo dnf install -y mesa-va-drivers-freeworld libva-utils easyeffects udiskie
    fi
fi
echo

# ── 2. session + portals ───────────────────────────────────────────────────
bold "2. Desktop portal fix (file pickers, Flatpak 'Show in folder', screen sharing)"
info "Starts graphical-session.target in Hyprland so xdg-desktop-portal can run."
if ask "Apply?" y; then
    run mkdir -p "$HOME/.config/systemd/user"
    run cp "$REPO_DIR/systemd/user/hyprland-session.target" "$HOME/.config/systemd/user/"
    add_snippet "$HYPR_CUSTOM/execs.lua" "session" "$REPO_DIR/hypr/custom/session.snippet.lua"
    run systemctl --user daemon-reload
fi
echo

# ── 3. power profiles ──────────────────────────────────────────────────────
bold "3. Automatic power mode: Balanced on charger, Power Saver on battery"
if ! has_battery; then
    info "No battery found (desktop PC): skipped."
    if systemctl --user is-enabled power-profile-auto.service >/dev/null 2>&1; then
        run systemctl --user disable --now power-profile-auto.service
        ok "turned off power-profile-auto (left over from an earlier run)"
    fi
elif ask "Apply?" y; then
    run mkdir -p "$HOME/.local/bin" "$HOME/.config/systemd/user"
    run install -m 755 "$REPO_DIR/bin/power-profile-auto.sh" "$HOME/.local/bin/power-profile-auto.sh"
    run cp "$REPO_DIR/systemd/user/power-profile-auto.service" "$HOME/.config/systemd/user/"
    run systemctl --user daemon-reload
    run systemctl --user enable --now power-profile-auto.service
fi
echo

# ── 4. Hyprland tweaks ─────────────────────────────────────────────────────
bold "4. Hyprland tweaks"
ask "USB auto-mount at login (udiskie)?" y && add_snippet "$HYPR_CUSTOM/execs.lua" "automount" "$REPO_DIR/hypr/custom/automount.snippet.lua"
ask "Faster window animations (0.3 s -> 0.15 s)?" y && add_snippet "$HYPR_CUSTOM/general.lua" "animations" "$REPO_DIR/hypr/custom/animations.snippet.lua"
ask "Shortcuts: SUPER+Esc = settings, CTRL+SUPER+W = arrange widgets?" y && add_snippet "$HYPR_CUSTOM/keybinds.lua" "keybinds" "$REPO_DIR/hypr/custom/keybinds.snippet.lua"
vendor=$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || true)
asus_default=n; [[ $vendor == *ASUS* ]] && has_battery && asus_default=y   # ASUS laptops, not ASUS motherboards
if ask "ASUS laptop keys (touchpad / camera / MyASUS)? [detected vendor: ${vendor:-unknown}]" $asus_default; then
    run mkdir -p "$HYPR_CUSTOM/scripts"
    run install -m 755 "$REPO_DIR/hypr/custom/scripts/touchpad-toggle.sh" "$REPO_DIR/hypr/custom/scripts/camera-toggle.sh" "$HYPR_CUSTOM/scripts/"
    add_snippet "$HYPR_CUSTOM/keybinds.lua" "asus-keys" "$REPO_DIR/hypr/custom/asus-keys.snippet.lua"
fi
echo

# ── 5. Electron / Chromium apps ────────────────────────────────────────────
bold "5. Fix 1-second freeze + black flash when Chromium/Electron apps go fullscreen"
info "Brave/Chrome, VS Code & Electron apps: XWayland (Vulkan made Brave's GPU crash in daily use)"
info "Also turns on GPU video decoding in Brave/Chrome and uses GNOME Keyring for passwords."
if ask "Apply to the apps you have installed?" y; then
    chromium_flags="--ozone-platform=x11 --enable-features=AcceleratedVideoDecodeLinuxGL,AcceleratedVideoDecodeLinuxZeroCopyGL,VaapiVideoDecoder,VaapiIgnoreDriverChecks --password-store=gnome-libsecret"
    # Brave/Chrome under XWayland ignore both GNOME's text scaling and Xft.dpi (Electron
    # apps do read Xft.dpi): pass the same scale explicitly so pages aren't smaller.
    tsf=$(gsettings get org.gnome.desktop.interface text-scaling-factor 2>/dev/null || echo 1)
    if awk -v f="$tsf" 'BEGIN{exit !(f+0 > 0 && (f+0 < 0.99 || f+0 > 1.01))}'; then
        chromium_flags="--ozone-platform=x11 --force-device-scale-factor=$tsf ${chromium_flags#--ozone-platform=x11 }"
        info "Brave/Chrome scale: $tsf (from GNOME text scaling)"
    fi
    for f in brave-browser.desktop brave-browser-beta.desktop com.brave.Browser.desktop com.brave.Browser.beta.desktop \
             google-chrome.desktop com.google.Chrome.desktop; do
        patch_desktop "$f" "$chromium_flags" || true
    done
    for f in com.microsoft.VSCode.desktop com.microsoft.VSCode.UrlHandler.desktop code.desktop code-url-handler.desktop \
             excalidraw-desktop.desktop; do
        patch_desktop "$f" "--ozone-platform=x11" || true
    done
    # Any other native Electron/Chromium app (Postman, Discord .rpm, Claude Desktop, ...):
    # its binary sits next to chrome_crashpad_handler / v8_context_snapshot.bin.
    for src in /usr/share/applications/*.desktop; do
        f=$(basename "$src")
        [[ -f $APPS_DIR/$f ]] && continue                     # already has a user copy
        grep -q -- "--ozone-platform" "$src" && continue
        case $f in brave-*|google-chrome*|chromium*|microsoft-edge*|vivaldi*|opera*) continue ;; esac
        exe=$(sed -n 's/^Exec=//p' "$src" | head -1 | awk '{print $1}')
        exe=$(command -v -- "$exe" 2>/dev/null) || continue
        exe=$(readlink -f -- "$exe"); dir=$(dirname -- "$exe")
        if [[ $(head -c2 -- "$exe" 2>/dev/null) == "#!" ]]; then   # wrapper script: look for the real binary dir
            real=$(grep -oE '/(opt|usr/lib(64)?|usr/share)/[^ "'"'"']+' -- "$exe" | head -1 || true)
            if [[ -n $real ]]; then [[ -d $real ]] && dir=$real || dir=$(dirname -- "$real"); fi
        fi
        [[ -f $dir/chrome_crashpad_handler || -f $dir/v8_context_snapshot.bin ]] || continue
        patch_desktop "$f" "--ozone-platform=x11" || true
    done
    run update-desktop-database "$APPS_DIR" 2>/dev/null || true

    # Flatpak Electron apps (Notion, Discord, Slack, ...). Launcher flags are not enough:
    # some (Notion) add --ozone-platform=wayland themselves when XDG_SESSION_TYPE=wayland,
    # and Flatpak's "fallback-x11" hides $DISPLAY while the Wayland socket is allowed.
    if command -v flatpak >/dev/null; then
        for app in $(flatpak list --app --columns=application 2>/dev/null); do
            flatpak info -m "$app" 2>/dev/null | grep -q '^base=app/org.electronjs.Electron2.BaseApp' || continue
            loc=$(flatpak info -l "$app" 2>/dev/null) || continue          # real Electron app, not e.g. Zoom (Qt + CEF)
            [[ -n $(find "$loc/files" -maxdepth 6 -name app.asar -print -quit 2>/dev/null) ]] || continue
            if flatpak override --user --show "$app" 2>/dev/null | grep -q 'ELECTRON_OZONE_PLATFORM_HINT=x11'; then
                ok "$app already on XWayland"; continue
            fi
            run flatpak override --user --env=XDG_SESSION_TYPE=x11 --env=ELECTRON_OZONE_PLATFORM_HINT=x11 \
                --nosocket=fallback-x11 --socket=x11 "$app"
            (( DRY )) || ok "$app -> XWayland (undo: flatpak override --user --reset $app)"
        done
    fi

    # XWayland apps ignore GNOME's text-scaling-factor (Wayland apps honour it) and read
    # Xft.dpi instead -> without this their text is smaller than everything else.
    run install -D -m 755 "$REPO_DIR/bin/xwayland-dpi.sh" "$HOME/.local/bin/xwayland-dpi.sh"
    add_snippet "$HYPR_CUSTOM/execs.lua" "xwayland-dpi" "$REPO_DIR/hypr/custom/xwayland-dpi.snippet.lua"
    if (( ! DRY )) && [[ -n ${DISPLAY:-} ]]; then "$HOME/.local/bin/xwayland-dpi.sh" >/dev/null 2>&1 && ok "Xft.dpi set (restart open apps to see it)" || true; fi

    # VS Code: GNOME Keyring under Hyprland (otherwise it asks for "weaker encryption")
    argv="$HOME/.vscode/argv.json"
    if [[ -f $argv ]] && ! grep -q '"password-store"' "$argv"; then
        if (( DRY )); then info "[dry-run] would add password-store to $argv"
        else
            backup "$argv"
            python3 -I - "$argv" <<'PY'
import re, sys
p = sys.argv[1]; s = open(p).read()
i = s.rstrip().rfind("}")
head = s[:i].rstrip()
# strip trailing comments to see if the last real entry needs a comma
code = re.sub(r"//[^\n]*", "", head).rstrip()
sep = "" if code.endswith("{") or code.endswith(",") else ","
s = head + sep + '\n\n\t// Use GNOME Keyring for secrets under Hyprland\n\t"password-store": "gnome-libsecret"\n}\n'
open(p, "w").write(s)
PY
            ok "VS Code now uses GNOME Keyring"
        fi
    fi

    # Make SUPER+W / SUPER+C go through the patched launchers
    for pair in "browser:brave-browser-beta.desktop brave-browser.desktop google-chrome.desktop" \
                "codeEditor:com.microsoft.VSCode.desktop code.desktop"; do
        var=${pair%%:*}
        for f in ${pair#*:}; do
            if [[ -f $APPS_DIR/$f ]]; then
                begin="-- >>> fedora-hyprland-setup: $var"
                if ! grep -qF -- "$begin" "$HYPR_CUSTOM/variables.lua" 2>/dev/null; then
                    tmp=$(mktemp); echo "$var = \"gtk-launch ${f%.desktop}\"" > "$tmp"
                    add_snippet "$HYPR_CUSTOM/variables.lua" "$var" "$tmp"; rm -f "$tmp"
                fi
                break
            fi
        done
    done
fi
echo

# ── 6. end4-pC: settings + widgets ─────────────────────────────────────────
bold "6. end4-pC shell"
if [[ -d $SHELL_DIR ]]; then
    ask "Tweaks: dnf for updates, battery + keyboard layout + power mode in the bar, no black flash on fullscreen?" y \
        && ii_config tweaks || true
    info "Widgets: GitHub contributions, Prayer Times (desktop + bar), auto-arrange,"
    info "a charge-limit button on the bar's battery icon, Pinterest wallpapers + Wallhaven search fix"
    if ask "Install the end4-pC additions?" y; then
        patch="$REPO_DIR/end4-pC/widgets-and-auto-arrange.patch"
        rel="end4-pC/widgets-and-auto-arrange.patch"
        if git -C "$SHELL_DIR" apply --reverse --check "$patch" 2>/dev/null; then
            ok "already installed (latest version)"
        elif git -C "$SHELL_DIR" apply --check "$patch" 2>/dev/null; then
            run git -C "$SHELL_DIR" apply "$patch"
            ok "installed — add widgets via right-click on the desktop → Widgets"
        else
            # An older version may be installed: find it in this repo's history,
            # undo it, then apply the new one.
            upgraded=0
            for rev in $(git -C "$REPO_DIR" log --format=%h -- "$rel" 2>/dev/null); do
                old=$(mktemp)
                git -C "$REPO_DIR" show "$rev:$rel" > "$old" 2>/dev/null || { rm -f "$old"; continue; }
                if git -C "$SHELL_DIR" apply --reverse --check "$old" 2>/dev/null; then
                    if (( DRY )); then info "[dry-run] would upgrade from version $rev"
                    else
                        git -C "$SHELL_DIR" apply --reverse "$old" && git -C "$SHELL_DIR" apply "$patch" \
                            && ok "upgraded from version $rev"
                    fi
                    upgraded=1; rm -f "$old"; break
                fi
                rm -f "$old"
            done
            (( upgraded )) || warn "the patch doesn't apply to your end4-pC version (update end4-pC or open an issue)"
        fi
    fi

    # Keyboard layout. end4-pC rewrites hypr/hyprland/shellOverrides/main.lua from its own
    # setting (hyprland.input.kbLayout, default "us") every time it starts, so the layout has
    # to be set there, not in the Hyprland config, or it goes back to US after a reboot.
    kb=$(detect_keyboard || true)
    kb_layouts=${kb%%|*} kb_variants=${kb#*|}
    current_kb=$(ii_kb_layout)
    if [[ -n $kb && $kb_layouts != us && ( -z $current_kb || $current_kb == us ) && -f $II_CONFIG ]]; then
        info "Hyprland uses a US keyboard; your GNOME layout is: $kb_layouts ${kb_variants:+(variant $kb_variants)}"
        if ask "Use the same keyboard layout in Hyprland?" y; then
            ii_config "kblayout=$kb_layouts"
            # Variants/options go in custom/general.lua (end4-pC doesn't manage them).
            if [[ ${kb_variants//,/} != "" || $kb_layouts == *,* ]]; then
                opts=""; [[ $kb_layouts == *,* ]] && opts=', kb_options = "grp:alt_shift_toggle"'
                tmp=$(mktemp)
                echo "hl.config({ input = { kb_variant = \"$kb_variants\"$opts } })" > "$tmp"
                add_snippet "$HYPR_CUSTOM/general.lua" "keyboard" "$tmp"; rm -f "$tmp"
                [[ $kb_layouts == *,* ]] && info "Switch layouts with Alt+Shift."
            fi
            # Apply now too, so layout and variants match until end4-pC rewrites the file itself.
            overrides="$HOME/.config/hypr/hyprland/shellOverrides/main.lua"
            [[ -f $overrides ]] && run sed -i "s/kb_layout = \"[^\"]*\"/kb_layout = \"$kb_layouts\"/" "$overrides"
            [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]] && run hyprctl reload >/dev/null || true
        fi
    fi
fi
echo

# ── 7. boot straight into Hyprland ─────────────────────────────────────────
bold "7. Boot straight to the Hyprland lock screen (one password instead of two)"
info "GDM logs you in automatically, then end4-pC locks the screen immediately."
info "Your lock-screen password also unlocks the keyring. Skip this on shared computers."
if ask "Enable auto-login + lock on startup?" n; then
    ii_config lock-on-startup || true
    if ! grep -q '^AutomaticLoginEnable' /etc/gdm/custom.conf 2>/dev/null; then
        run sudo sed -i.bak "/^\[daemon\]/a AutomaticLoginEnable=True\nAutomaticLogin=$USER" /etc/gdm/custom.conf
        ok "GDM auto-login enabled (undo: sudo cp /etc/gdm/custom.conf.bak /etc/gdm/custom.conf)"
    else
        ok "auto-login already enabled"
    fi
fi
echo

bold "Done."
info "Log out and back in to Hyprland (or reboot) so every change is active."
info "Restart the shell any time with Ctrl+Super+R."
