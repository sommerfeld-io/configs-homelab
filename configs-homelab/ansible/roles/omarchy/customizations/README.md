# Role: Omarchy Customizations

Omarchy (Arch/Hyprland) specific customizations that don't fit into any of the other roles.

The role is intended to be included on every machine (like the other roles in `../omarchy`), but all tasks run inside a `block` guarded by `when: ansible_facts['os_family'] == "Archlinux"`. This makes the role a no-op on Ubuntu/RasPi hosts, so it can safely run in the same playbook as non-Arch machines and does not need to be excluded there.

`tasks/main.yml` only imports further task files - one subfolder per customization, each with its own tasks and assets. More will be added over time.

## Customizations

### GitHub Theme (`github-theme`)

Installs a custom Omarchy theme to `~/.config/omarchy/themes/{{ customizations_github_theme_name }}`. The theme follows the same file layout as the built-in `Tokyo Night` theme (`colors.toml`, `icons.theme`, `neovim.lua`, `vscode.json`, `shell.lock.toml`, `keyboard.rgb`, `backgrounds/`), but the palette in `colors.toml` is recolored to resemble GitHub's dark mode (Primer dark) instead.

The wallpapers shipped with the theme were originally sourced from `ansible-roles-collection/filesystem` (since removed there as unused) and copied into `files/themes/github/backgrounds/` so the whole theme - colors and wallpapers - is version controlled in this role instead of only existing on a target machine.

Omarchy picks the initial wallpaper for a theme by sorting the files in `backgrounds/` and taking the first one, then cycles through the rest in that order. `11.jpg` is shipped as `0-11.jpg` so it sorts first and is used as the default background when the theme is applied for the first time.

> **:bulb: NOTE:** Cosmetic-only assets that other themes ship (`preview.png`, `preview-unlock.png`, `unlock.png`) are generated screenshots, not hand-authored config, and are intentionally left out. The theme works without them, it's just missing a preview image in the theme picker.

Tasks and files for this customization live in `tasks/themes/github/` and `files/themes/github/`.

Switch to the theme once it has been rolled out:

```bash
omarchy-theme-set "{{ customizations_github_theme_name }}"
```

### Keybindings (`keybindings`)

Omarchy's default `SUPER+SHIFT+RETURN` (and `SUPER+SHIFT+B`, private browsing) keybindings don't launch a fixed browser binary - they run `/usr/share/omarchy/bin/omarchy-launch-browser`, which resolves the browser to open via `xdg-settings get default-web-browser`. That command reads the `[Default Applications]` section of `~/.config/mimeapps.list`.

Instead of touching `bindings.lua`, this customization sets `{{ customizations_default_browser }}` as the default handler for `text/html`, `x-scheme-handler/http`, `x-scheme-handler/https`, `x-scheme-handler/about` and `x-scheme-handler/unknown` in `~/.config/mimeapps.list`. This makes every browser-launching keybinding (and any other app that opens links via the desktop default) open Firefox instead of Chromium.

On top of that, `SUPER+SHIFT+RETURN` is explicitly rebound (in the ansible-managed block in `~/.config/hypr/bindings.lua`, see below) to launch `firefox` directly via `{ launch = "firefox" }`. This way the keybinding opens Firefox regardless of whether `omarchy-launch-browser` resolves the xdg default browser correctly.

It also rebinds a handful of `SUPER+SHIFT+<key>` shortcuts (in an ansible-managed block in `~/.config/hypr/bindings.lua`) to open specific web apps frameless (no address bar/tabs), via Omarchy's `{ webapp = "..." }` binding helper:

| Keybinding      | App             | URL                                                        | Default it replaces |
|-----------------|-----------------|------------------------------------------------------------|---------------------|
| `SUPER+SHIFT+P` | GitHub Project  | `https://github.com/orgs/sommerfeld-io/projects/1/views/1` | Google Photos       |
| `SUPER+SHIFT+W` | WhatsApp        | `https://web.whatsapp.com`                                 | Omawrite            |
| `SUPER+SHIFT+G` | Grafana         | `https://sommerfeldio.grafana.net`                         | Signal              |
| `SUPER+SHIFT+M` | Google Mail     | `https://mail.google.com/mail/u/0/?hl=de&tab=wm#inbox`     | Music (Spotify)     |
| `SUPER+SHIFT+N` | Google Calendar | `https://calendar.google.com/calendar/u/0/r?pli=1`         | Editor              |

Each of these keys ships an Omarchy default binding, so the block unbinds it first before adding the new one. `{ webapp = "..." }` resolves to `omarchy-launch-webapp`, which opens the URL via the installed Chromium-family browser's `--app` mode (frameless) regardless of the Firefox default-browser change above - `omarchy-launch-webapp` falls back to `chromium.desktop` for non-Chromium browsers. `focus = true` makes repeat presses refocus the already-open window instead of opening a duplicate.

Tasks for this customization live in `tasks/keybindings/`.

### Waybar Workspaces (`waybar`)

Omarchy's Waybar (top bar) only lists workspaces `1` - `5` as persistent in the `hyprland/workspaces` module of `~/.config/waybar/config.jsonc`, so workspaces `6` - `10` only show up in the upper left corner while they hold a window. This customization replaces the `persistent-workspaces` object with all ten workspaces (`1` - `10`), so every workspace reachable via the number keys is always visible. The module's `format-icons` already label workspace `10` as `0`, matching the `0` key.

The file is only changed if it exists (i.e. on actual Omarchy hosts). Because `config.jsonc` may contain comments, the object is replaced in place via regex instead of parsing and rewriting the file as JSON. On change, a handler sends `SIGUSR2` to the running Waybar (as `{{ default_user }}`), which makes it reload its config without a restart.

Tasks for this customization live in `tasks/waybar/`.

### File Manager Hidden Files (`file-manager`)

Omarchy's file manager (Nautilus) hides dotfiles until `Ctrl+H` is pressed. Nautilus is a GTK4 app and reads this from the global `show-hidden` key of the `org.gtk.gtk4.Settings.FileChooser` schema, so this customization sets that key to `{{ customizations_file_manager_show_hidden }}`. With `true`, every folder shows hidden files by default, and so do GTK4 file picker dialogs. The same key of the GTK3 schema `org.gtk.Settings.FileChooser` is set too, so GTK3 file dialogs behave the same.

The settings live in the user's dconf database (`~/.config/dconf/user`). Because the role runs as root without access to the user's desktop session bus, each `gsettings` call runs as `{{ default_user }}` (via `runuser`) inside a short-lived D-Bus session (`dbus-run-session`). The current value is read first and only written when it differs, so re-runs report no change. A schema that is not installed (e.g. on vanilla Arch or test containers without GTK) is skipped.

Tasks for this customization live in `tasks/file-manager/`.

### Clock Format (`clock`)

Sets the date format of the clock in the Omarchy bar (Quickshell) to `{{ customizations_clock_format }}`, e.g. `Tuesday 2026-12-29 08:51` instead of Omarchy's default `Tuesday 08:51`. The value uses Qt date format syntax, not strftime. The alternate and vertical formats are left alone.

The format is the `format` option of the `omarchy.clock` widget in `~/.config/omarchy/shell.json`. The current value is read with `omarchy bar get` and only written when it differs, with `omarchy bar set` as `{{ default_user }}`. The running shell then updates that one option and keeps the rest of the file. When the format has to change but no Omarchy shell is running (nobody logged in to the desktop), the play fails with a message. Hosts without `omarchy-bar` are skipped.

> **:bulb: NOTE:** A right click on the clock switches to the next format and saves it in the same `format` option, so the next playbook run sets it back to `{{ customizations_clock_format }}`.

Tasks for this customization live in `tasks/clock/`.

## Expected Variables

| Variable             | Description                                                          |
|----------------------|----------------------------------------------------------------------|
| `{{ default_user }}` | The user to install and configure for (typically the logged-in user) |

## Optional Variables

The following variables are optional and have default values:

| Variable                                        | Description                                                                           | Default                 |
|-------------------------------------------------|---------------------------------------------------------------------------------------|-------------------------|
| `{{ customizations_github_theme_name }}`        | Name of the installed theme (the target directory under `~/.config/omarchy/themes/`)  | `github-dark`           |
| `{{ customizations_default_browser }}`          | Desktop file (`xdg-settings`/`mimeapps.list` entry) set as the system default browser | `firefox.desktop`       |
| `{{ customizations_file_manager_show_hidden }}` | Whether the file manager (and GTK file dialogs) show hidden files in every folder     | `true`                  |
| `{{ customizations_clock_format }}`             | Format of the clock in the Omarchy bar (Qt date format syntax)                        | `dddd yyyy-MM-dd HH:mm` |

## Requirements

- Minimum Ansible version: `2.22.0` (`min_ansible_version` in `meta/main.yml`)
