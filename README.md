<p align="center">
  <img src="assets/banner.svg" alt="Flawed Shell - quiet by default." width="720"/>
</p>

**Flawed Shell** — a Quickshell shell for Hyprland: bar, control menu, notifications, matugen/manual theming, night light, and optional cava visualizer.

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-3b3b3b?style=flat-square&labelColor=1c1c1c" alt="license: MIT"/></a>
  <a href="https://quickshell.outfoxxed.me/"><img src="https://img.shields.io/badge/quickshell-hyprland-5a4b6e?style=flat-square&labelColor=1c1c1c" alt="built on quickshell for hyprland"/></a>
</p>

<p align="center">
  <img src="assets/showcase.png" alt="Flawed Shell showcase" width="900"/>
</p>

## Install

Requires `git`, Hyprland, and a current Quickshell build with the Hyprland, Wayland layer-shell, Widgets, Io, Bluetooth, Mpris, Notifications, PipeWire, SystemTray, and UPower modules.

```bash
git clone https://github.com/Flawedexa/Flawed-Shell
cd Flawed-Shell
bash scripts/install.sh
```

The installer copies Flawed Shell to `$XDG_CONFIG_HOME/Flawed-Shell`, backs up existing files, and adds a marked Hyprland autostart block. Restart Hyprland, then verify with `bash scripts/check.sh`. Remove everything again with `bash scripts/uninstall.sh`.

## Optional tools

Each widget detects its tool at runtime; missing tools hide or trim the widget, nothing breaks.

| tool | enables |
|---|---|
| `pipewire` + `wireplumber` | volume, output picker |
| `upower` | battery |
| `nmcli` | network, Wi-Fi list |
| `brightnessctl` | brightness |
| `hyprsunset` | night light |
| `matugen` | wallpaper theming |
| `cava` | media visualizer |
| `powerprofilesctl` | power profiles |
| `inotifywait` | screenshot feedback |
| `checkupdates` / `apt` / `dnf` / `zypper` / `xbps-install` | package update badge |
| `cliphist` + `wl-clipboard` | clipboard history popup (Super+V) |
| `zenity` | settings export/import file picker |

## Controls

| area | action |
|---|---|
| workspaces | left-click switches; click the active marker to open the menu, right-click it for quick actions; middle-click moves the focused window; scroll switches when enabled |
| launcher | Super+Space opens the native app launcher; type to filter, Enter launches |
| cheatsheet | Super+/ opens a searchable list of every Hyprland keybind |
| menu | Escape closes pickers and confirmations first, then the menu; click outside to close |
| clock | left-click opens the calendar; middle-click cycles seconds/date |
| weather | shows the current condition and temperature; click for the hourly forecast |
| fullscreen | the bar releases its strip while a fullscreen window is active and returns when you leave fullscreen |
| calendar | scroll, arrows, or Left/Right changes month; the header jumps back to today |
| media | left-click play/pause; middle-click focuses the player; scroll skips tracks |
| volume | scroll adjusts; left-click mutes |
| brightness | scroll adjusts; arrow keys when focused |
| tray | left-click focuses/activates; middle-click secondary activate; right-click opens the menu; resting the pointer reveals the app name |
| history | click an entry to expand its full text; hover for per-item dismiss |
| clipboard | Super+V opens the history popup; type to filter, Enter or click copies, Space pins, Delete removes, and Clear history keeps pins |
| settings | Ctrl+F searches sections; General → Backup exports or imports settings as JSON, and an import asks to confirm |
| updates | shell updates install only after confirmation; background checks only update the badge |

Clipboard pins are copied into `~/.local/state/flawed-shell/clipboard`, so clearing history or evicting old cliphist entries never drops them.

Wallpaper theming lives in Settings → Theme → Source → Wallpaper. The palette is regenerated from the current image with `matugen` (Balanced/Vivid/Muted moods), cached in `last-theme.json` so a restart paints correctly before the first run, and refreshed automatically when the wallpaper changes. Script it with `qs ipc -p ~/.config/Flawed-Shell call theme refresh` or `call theme palette vivid`. The weather popup can be scripted the same way with `call weather toggle` (or `show` / `hide`), and `call weather status` reports the last fetch.

With **Theme apps** on, the same palette is written to Hyprland's scheme cache, foot's `[colors-dark]` block, the GTK 3/4 colour defines, and the Qt colour scheme, so windows and terminals follow the wallpaper too. GTK gets a marked block appended to `gtk.css` (user rules are preserved), and foot/Qt originals are backed up in `~/.local/state/flawed-shell/theme`; turning the setting off restores them. Hyprland's window borders can follow the accent independently via **Tint window borders**. **Rotate wallpapers** cycles through the wallpaper folder on a 30m/1h/6h/24h schedule; `call wallpaper next` skips one manually and `call wallpaper status` reports the rotation state.

The floating OSD island sizes itself to its contents and can show a compact now-playing card (cover + title only) via Settings → Notifications → OSD → **Compact track card**. Track-change cards are suppressed while a fullscreen window is focused; volume and brightness still show. `call osd status` reports the live island state, and `call osd testMedia` exercises the media row without a player.

Fullscreen, menu-open and active-player state is owned by `services/SessionState.qml`. The bar, OSD, notification server, wallpaper reload and cava all read that one watcher instead of probing Hyprland or MPRIS separately, so they agree on what the session is doing.

## Resource use

Idle sits around 0.8% CPU and ~100 MB PSS (RSS reads higher because it counts shared Qt/graphics mappings in full). The cava visualizer is the main optional cost and runs only while media is playing. Measure your own session with `bash scripts/bench.sh 10`.

## Tests

```bash
bash scripts/ci-lint.sh            # structural lint + logic/theme/live checks
bash scripts/test-qml-headless.sh  # type-check every QML file
bash scripts/test-qml-logic.sh     # QtQuickTest for the OSD rules
python3 scripts/test-session-ipc.py [--toggle]  # live shell assertions
```

The OSD decision rules live in `services/OsdLogic.js` so they can be unit-tested with mocked fullscreen/menu/media inputs; `test-session-ipc.py` cross-checks the running shell's `osd`/`notif` state against Hyprland and MPRIS, and `--toggle` flips the focused window through fullscreen to prove the live wiring (both scripts skip cleanly when no shell or Qt test runner is available).

## Troubleshooting

```bash
bash scripts/check.sh   # tool/service checks + smoke launch
qs -p shell.qml         # run in the foreground to see errors
```

Optional warnings from `check.sh` are usually fine; a smoke-launch `FAIL` means startup broke. If notifications never appear, another daemon likely owns `org.freedesktop.Notifications`.

## License

MIT (c) s3rven, Flawedexa
