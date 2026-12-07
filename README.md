# Dim It Omarchy

Dim It is a standalone Omarchy shell plugin. It is **not a fork of a stock Omarchy plugin**. It integrates with Omarchy's shell, bar, theme, lock, and idle behavior. The upstream reference is [Omarchy](https://github.com/omacom/omarchy), especially its [shell bar](https://github.com/omacom/omarchy/tree/master/shell/plugins/bar) and [native idle service](https://github.com/omacom/omarchy/tree/master/shell/plugins/services/idle). The optional [Omarchy Override Clock (`zm.clock`) widget](https://github.com/zmata535-dev/omarchy-override-clock) provides Dim-It's clock blink integration. Dim It does not copy or modify Omarchy's stock files.

Dim It Omarchy is licensed under the [MIT License](LICENSE).

## Install

```sh
omarchy plugin add https://github.com/zmata535-dev/Omarchy-Dim-It.git --enable
```

To install without enabling it immediately, omit `--enable`; Omarchy will ask
whether to enable the plugin after copying it. Review the source before
enabling it: plugins run inside the desktop shell with the access of your user
account.

The plugin's settings are saved in `~/.config/omarchy/dim-it.json`. Its temporary bar foreground override is applied through the user-owned `~/.config/omarchy/shell.toml`; no stock Omarchy files are changed.

## Behavior

### Auto-hide bar

Auto-hide is enabled by default and can be turned off in the settings card. Dim It reads the bar position from `~/.config/omarchy/shell.json`, polls `hyprctl cursorpos` while the bar is visible, and hides the bar after the pointer stays outside its bar-height area for 900 ms. It uses `omarchy toggle bar on` to hide the bar. A four-pixel layer-shell edge appears, inset from the corners; hovering it shows the bar again with `omarchy toggle bar off`. Opening a popup card also reveals and holds the bar open. Disabling auto-hide while the bar is hidden shows it again.

Auto-hide needs `hyprctl cursorpos` to work in the graphical session and the Omarchy `omarchy` command to be on `PATH`. If auto-hide leaves the bar hidden, force it visible with:

```sh
omarchy toggle bar off
```

### Idle actions and display dimming

Dim It has a Quickshell `IdleMonitor` that respects Wayland idle inhibitors. After activity stops, the independent display-dim, bar-color, monitor-off, screensaver, and lock delays are counted from the idle cycle. Display dimming saves the current brightness and applies the selected percentage with `omarchy-brightness-display`; activity restores the saved brightness. Monitor-off uses Hyprland DPMS dispatch and is re-enabled on activity. Screensaver and lock are managed by Dim It only while Omarchy Idle is disabled.

`Bar Color During Playback` is a separate option for the bar-color timer only. When enabled and an MPRIS player is playing, a second Quickshell idle monitor ignores inhibitors and can still gray the bar. It does not make display dimming, screensaver, monitor-off, or lock ignore inhibitors.

### Temporary bar foreground

When the bar-color timer activates, Dim It temporarily overrides the shared bar text and active foreground through the user's `shell.toml`, and sets the bar background to fully transparent. The foreground choice is **Very Dark** or **Black**. Very Dark is calculated from the current theme's bar foreground; Black uses black. On activity, manual restore, disable, or service unload, Dim It reads the currently active theme and restores its `[bar] text` and `[bar] active` colors. The helper avoids restoring a stale foreground from before a theme change.

The helper is `bar-foreground.py`; it edits only the two `[bar]` foreground values in `~/.config/omarchy/shell.toml`, preserving unrelated configuration. The background transparency is saved and restored along with the temporary foreground override.

### Clock blink

The optional clock blink is implemented by [Omarchy Override Clock (`zm.clock`)](https://github.com/zmata535-dev/omarchy-override-clock), not by Dim It's service. For it to be visible, `zm.clock` must be on the bar and its widget implementation must include the Dim-It status integration. It receives its phase from Dim-It's existing idle-action timer, so the clock has no separate blink timer and stays synchronized with the bar-color timer. While the bar-color timer or the manual test is active, the clock alternates every second: **white and black** if the display is not dimmed, or **gray (`#808080`) and black** if the display is dimmed. Turning off clock blinking returns the clock to the bar's normal foreground. When Dim-It is inactive, the clock follows the theme/bar foreground.

### Omarchy Idle override

Dim It checks whether the `omarchy.idle` plugin is enabled. When enabled, Omarchy owns the screensaver and lock actions. Dim It's screensaver and lock controls read and write `idle.screensaver` and `idle.lock` in `~/.config/omarchy/shell.json`, so those settings stay in sync with Omarchy. Dim It does not launch a duplicate screensaver or lock timer in this mode. Display dim, bar color, and monitor-off remain managed by Dim It's Quickshell idle monitor.

When Omarchy Idle is disabled, Dim It uses its own saved screensaver and lock values from `dim-it.json`, launches `omarchy-launch-screensaver`, and calls Omarchy's native lock command (`omarchy-system-lock`). If the `omarchy.idle` plugin cannot be found or its state cannot be read, the settings UI reports that it is still checking; it does not assume Omarchy Idle is off and write native idle values.

## Dependencies and fallbacks

| Dependency | Use | Fallback or recovery |
|---|---|---|
| Omarchy shell and plugin IPC (`omarchy-shell`) | Loads the service/widget, reports plugin state, reloads settings, and provides the native lock status/action. | Check `omarchy-shell dim-it.service status`; reload the shell with `omarchy restart shell`. |
| Omarchy CLI (`omarchy`) | Auto-hide shows and hides the bar with `omarchy toggle bar off/on`. | Show a hidden bar with `omarchy toggle bar off`. |
| Hyprland `hyprctl` and Omarchy's `hl.dsp` dispatchers | Cursor position for auto-hide; DPMS for monitor-off/on. | Auto-hide needs `hyprctl cursorpos`; monitor power needs the Omarchy Hyprland dispatchers. If unavailable, turn auto-hide/monitor-off off in settings. |
| `omarchy-brightness-display` | Applies and restores display brightness. | Use the display's brightness controls and manually restore the foreground below if necessary. |
| Python 3.11+ standard library | `bar-foreground.py` uses `tomllib` to read active theme colors and safely update the user's TOML configuration. | Run the helper with the system `python3`; no third-party Python packages are required. |
| Quickshell MPRIS and Wayland idle-monitor APIs | Detect media playback and idle/inhibitor state. | Without MPRIS playback information, the playback-only bar-color override cannot activate. Normal inhibitor-respecting idle actions remain available. |
| [Omarchy Override Clock (`zm.clock`)](https://github.com/zmata535-dev/omarchy-override-clock) (optional) | Displays the Dim-It clock blink state through its `omarchy.clock` IPC target. | Without the integrated clock widget, other bar widgets still use the temporary foreground, but the clock does not blink. |

## Remove

Disable and remove the plugin with:

```sh
omarchy plugin remove io.github.zmata535-dev.dim-it-omarchy
```

This removes the plugin managed by Omarchy. Dim It's settings remain in
`~/.config/omarchy/dim-it.json`; remove that file yourself if you also want to
delete your saved settings. If the bar foreground was left overridden after an
unexpected shell exit, restore the current theme colors with the recovery
command below before removing the plugin.

Dim-It's timer/status IPC calls are:

```sh
omarchy-shell dim-it.service status
omarchy-shell dim-it.service triggerDim     # manually test display dim
omarchy-shell dim-it.service triggerActive  # simulate activity and restore
omarchy-shell dim-it.service reloadSettings
```

If the bar foreground needs manual recovery, restore the active theme colors and saved bar background with:

```sh
python3 ~/.config/omarchy/plugins/io.github.zmata535-dev.dim-it-omarchy/bar-foreground.py restore
```

To inspect the temporary bar setting, see `[bar]` in `~/.config/omarchy/shell.toml`; the helper's saved restore state is under `~/.local/state/omarchy/plugins/dim-it/`.
