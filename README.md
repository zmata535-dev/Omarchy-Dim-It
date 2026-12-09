# Dim It Omarchy

Dim It is a standalone Omarchy shell plugin. It is **not a fork of a stock Omarchy plugin**. It integrates with Omarchy's shell, bar, theme, lock, and idle behavior. The upstream reference is [Omarchy](https://github.com/omacom/omarchy), especially its [shell bar](https://github.com/omacom/omarchy/tree/master/shell/plugins/bar) and [native idle service](https://github.com/omacom/omarchy/tree/master/shell/plugins/services/idle). Dim It does not copy or modify Omarchy's stock files.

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

### Idle actions and display dimming

Dim It uses Quickshell `IdleMonitor` events for the independent display-dim, bar-color, monitor-off, screensaver, and lock deadlines. It has no QML `Timer` components, ticking countdown, or clock blink. Display dimming saves the current brightness and applies the selected percentage with `omarchy-brightness-display`; activity restores the saved brightness. Monitor-off uses Hyprland DPMS dispatch and is re-enabled on activity. Screensaver and lock are managed by Dim It only while Omarchy Idle is disabled.

At the start of each idle cycle, Dim It records the focused Hyprland window and a pointer position inside it. On activity, after re-enabling a monitor if needed, it returns the pointer and keyboard focus to that window when it is still available.

`Bar Color During Playback` is a separate option for the bar-color deadline only. When enabled and an MPRIS player is playing, a second Quickshell idle monitor ignores inhibitors and can still gray the bar. It does not make display dimming, screensaver, monitor-off, or lock ignore inhibitors.

### Temporary bar foreground

When the bar-color deadline is reached, Dim It temporarily overrides the shared bar text and active foreground through the user's `shell.toml`, and sets the bar background to fully transparent. Choose **Gray** or **Black**. Gray is calculated from the current theme's bar foreground; Black uses black. An optional clock blink uses the installed `zm.clock` plugin; choose a blink mode and phase duration from 1 to 10 seconds. If `zm.clock` supports `setBlinkModeWithDuration`, Dim It applies the selected duration to both phases; with an older version, it falls back to that plugin's one-second blink mode. If `zm.clock` is unavailable, bar graying continues without clock blinking. On activity, manual restore, disable, or service unload, Dim It reads the currently active theme and restores its `[bar] text` and `[bar] active` colors. The helper avoids restoring a stale foreground from before a theme change.

The card's **Test** button previews the selected bar color and, when enabled, the selected clock blink mode. It leaves the card open; press it again or close the card to stop the preview.

The helper is `bar-foreground.py`; it edits only the two `[bar]` foreground values in `~/.config/omarchy/shell.toml`, preserving unrelated configuration. The background transparency is saved and restored along with the temporary foreground override.

### Omarchy Idle override

Dim It checks whether the `omarchy.idle` plugin is enabled. When enabled, Omarchy owns the screensaver and lock actions. Dim It's screensaver and lock controls read and write `idle.screensaver` and `idle.lock` in `~/.config/omarchy/shell.json`, so those settings stay in sync with Omarchy. Dim It does not launch duplicate screensaver or lock actions in this mode. Display dim, bar color, and monitor-off remain managed by Dim It's Quickshell idle monitors.

When Omarchy Idle is disabled, Dim It uses its own saved screensaver and lock values from `dim-it.json`, launches `omarchy-launch-screensaver`, and calls Omarchy's native lock command (`omarchy-system-lock`). If the `omarchy.idle` plugin cannot be found or its state cannot be read, the settings UI reports that it is still checking; it does not assume Omarchy Idle is off and write native idle values.

## Dependencies and fallbacks

| Dependency | Use | Fallback or recovery |
|---|---|---|
| Omarchy shell and plugin IPC (`omarchy-shell`) | Loads the service/widget, reports plugin state, reloads settings, and provides the native lock status/action. | Check `omarchy-shell dim-it.service status`; reload the shell with `omarchy restart shell`. |
| Hyprland `hyprctl` and Omarchy's `hl.dsp` dispatchers | DPMS for monitor-off/on. | Monitor power needs the Omarchy Hyprland dispatchers; disable monitor-off in settings if unavailable. |
| `omarchy-brightness-display` | Applies and restores display brightness. | Use the display's brightness controls and manually restore the foreground below if necessary. |
| Python 3.11+ standard library | `bar-foreground.py` uses `tomllib` to read active theme colors and safely update the user's TOML configuration. | Run the helper with the system `python3`; no third-party Python packages are required. |
| Quickshell MPRIS and Wayland idle-monitor APIs | Detect media playback and idle/inhibitor state. | Without MPRIS playback information, the playback-only bar-color override cannot activate. Normal inhibitor-respecting idle actions remain available. |
| `zm.clock` plugin | Optional clock blink; `setBlinkModeWithDuration` applies the selected phase duration to both phases. | Older versions use their one-second `setBlinkMode`; if the plugin is unavailable, only clock blinking is skipped. |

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

Dim-It's service IPC commands are:

```sh
omarchy-shell dim-it.service status
omarchy-shell dim-it.service startBarGrayTest
omarchy-shell dim-it.service stopBarGrayTest
omarchy-shell dim-it.service reloadSettings
```

If the bar foreground needs manual recovery, restore the active theme colors and saved bar background with:

```sh
python3 ~/.config/omarchy/plugins/io.github.zmata535-dev.dim-it-omarchy/bar-foreground.py restore
```

To inspect the temporary bar setting, see `[bar]` in `~/.config/omarchy/shell.toml`; the helper's saved restore state is under `~/.local/state/omarchy/plugins/dim-it/`.
