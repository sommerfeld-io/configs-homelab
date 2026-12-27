# Role: Omarchy Plugins

Custom Omarchy shell plugins (bar widgets written in QML) and their rollout to `~/.config/omarchy/plugins/<plugin-id>/`.

The role is intended to be included on every machine (like the other roles in `../omarchy`), but all tasks run inside a `block` guarded by `when: ansible_facts['os_family'] == "Archlinux"`. This makes the role a no-op on Ubuntu/RasPi hosts. `playbooks/desktop.yml` runs it as one of its last tasks, after `gh` (`github-cli`) and `gcx` are installed.

Each plugin is self-contained: its files live in `files/<plugin-id>/` (`manifest.json`, `BarWidget.qml` with the data and the bar button, and `Card.qml` with the card it opens) and its tasks in `tasks/<plugin>/main.yml`. `tasks/enable.yml` enables all plugins listed in `plugins_ids`. The plugins are English only (no `i18n/` catalogs).

The `version` in each plugin's `manifest.json` follows the repository version. semantic-release bumps it on every release through `.github/workflows/assets/release.sh`, together with the InSpec profiles.

## Plugins

All four plugins work the same way:

- The bar shows the plugin's icon. The number next to it is the most important count, always in the bar's text color like the icon. The icon is dimmed when the CLI is not logged in or a refresh failed, and the tooltip says which.
- Left click opens a card with the details. Right click checks now. Otherwise they check on a timer: every 5 minutes (Grafana, GitHub), every minute (Docker), or every 3 seconds, 1.5 seconds while the card is open (System).
- Opening the Grafana or GitHub card shows the data of the last check and asks nothing, so opening it often costs no API requests (GitHub's search API allows 30 requests a minute; a GitHub check makes four, plus one core API request). The card's footer shows when the data was checked. Only while the CLI is not logged in or the last check failed does opening the card check again, to pick up a new login. Opening the Docker card checks again, since the local Docker daemon has no rate limit; its header shows the time of the check.
- When `gcx` or `gh` is not logged in, the card shows a button. It opens a terminal running the login command (`gcx login` or `gh auth login`). Log in there, then open the card again: it checks again while the CLI was logged out.
- The card follows the look of Omarchy's agents widget: a header with a large icon and a status line, sections divided by thin horizontal rules, colored state icons, and meter bars.
- Green is the theme's green, read from the current theme's `colors.toml` (the shell itself keeps only red and yellow). Red is the theme's urgent color, yellow its warning color.
- Grafana, GitHub and Docker run a fixed shell script on each refresh and read one JSON object from it; System reads files in `/proc` and starts no process. All text from the CLIs is shown as plain text, with at most 10 items per list (Docker: 200).

### Grafana Alerts (`sommerfeld-io.grafana-alerts`)

Firing and pending Grafana-managed alerts of the current `gcx` context. The bar shows the number of firing alerts next to the icon. With nothing firing it shows the icon alone.

The card's header icon and status tag are green ("ALL CLEAR") when nothing fires and red ("N FIRING") when something does. Below, the firing alerts each get a red alert icon and the pending ones a yellow clock icon, with their name, summary and how long they have been active.

| Purpose    | Command                                                                 |
|------------|-------------------------------------------------------------------------|
| Logged in? | `gcx config check` (exit code 0)                                        |
| Context    | `gcx config current-context`                                            |
| Alerts     | `gcx alert instances list --state firing -o json` and `--state pending` |
| Log in     | `gcx login`                                                             |

> **:bulb: NOTE:** `gcx config check` also fails when the Grafana stack cannot be reached, so the widget then shows "not logged in" as well.

### GitHub (`sommerfeld-io.github`)

Pull requests and issues in the `sommerfeld-io` GitHub organization (the `org` property in `BarWidget.qml`). The bar shows the number of open pull requests assigned to you. With none it shows the icon alone.

The card shows:

- the open pull requests in the organization (title, repo and number), each with a green pull-request icon,
- the open pull requests assigned to you (number, title and repo), with a meter bar of their share of all open pull requests,
- the number of open issues in the organization and of those assigned to you, with a meter bar of your share.

| Purpose          | Command                                                                                                                                     |
|------------------|---------------------------------------------------------------------------------------------------------------------------------------------|
| Logged in?       | `gh auth status` (exit code 0)                                                                                                              |
| User name        | `gh api user`                                                                                                                               |
| Counts and lists | `gh api search/issues` with `org:sommerfeld-io is:pr is:open`, `... assignee:@me`, `org:sommerfeld-io is:issue is:open`, `... assignee:@me` |
| Log in           | `gh auth login`                                                                                                                             |

### Docker (`sommerfeld-io.docker`)

The Docker containers on this machine, read with `docker ps --all` (the user needs access to the Docker daemon, which the `docker` role grants through the `docker` group). The bar shows the number of running containers next to the icon. An unhealthy container shows in the card's header tag and health column.

The card is wider than the other two. Its header shows the running and stopped counts and a status tag: green "ALL HEALTHY", or red "N UNHEALTHY". Below are two sections, running containers with a green play icon and stopped (but not deleted) containers with a red stop icon. Each container is one row of a table:

| Column | Content                                                                                     |
|--------|---------------------------------------------------------------------------------------------|
| Name   | Container name                                                                              |
| Image  | Image and tag                                                                               |
| Health | `healthy` (green), `unhealthy` (red), `starting` (yellow), or `—` without a health check    |
| Status | Docker's status text without the health: `Up 3 hours`, `Exited (0) 2 days ago`              |
| Ports  | Published (`9110→8080/tcp`) and exposed (`5432/tcp`) ports; IPv4 and IPv6 copies shown once |

A stopped container keeps the health of its last check, so the card shows it dimmed and uncolored. When the table is taller than the screen, it scrolls below the fixed header. When the Docker daemon cannot be reached, the icon is dimmed and the card shows Docker's error.

| Purpose    | Command                                 |
|------------|-----------------------------------------|
| Containers | `docker ps --all --format '{{json .}}'` |

### System (`sommerfeld-io.system`)

CPU and memory usage, load average and uptime of this machine, like the header of `htop`, without its process list. The bar shows the CPU icon and the total CPU usage.

The card shows:

- the host name, the number of cores and the uptime,
- a meter for all CPUs and one meter per core, in two columns,
- a memory meter with used memory and buffers / cache in two colors, and a swap meter,
- the load average for 1, 5 and 15 minutes, one bar each, filled to the load per core (a full bar is a load equal to the number of cores), and the number of tasks and of running tasks.

Meters and figures are green below 70%, yellow below 90%, and red from 90%.

| Value          | Source                                                                                                                            |
|----------------|-----------------------------------------------------------------------------------------------------------------------------------|
| CPU usage      | `/proc/stat`, the change of busy and total time between two readings                                                              |
| Memory         | `/proc/meminfo`: cache is `Cached + SReclaimable - Shmem`, used is `MemTotal - MemFree - Buffers - cache` (shared counts as used) |
| Load and tasks | `/proc/loadavg`                                                                                                                   |
| Uptime         | `/proc/uptime`                                                                                                                    |
| Host name      | `/proc/sys/kernel/hostname`                                                                                                       |

> **:bulb: NOTE:** The used memory is not the "used" column of `free`, which is total minus available memory.

## Enabling

Copying a plugin folder only installs the plugin. The running shell has to enable it. `tasks/enable.yml` runs as `default_user` and talks to the shell over `omarchy-shell` IPC, which also works from an SSH session:

1. `omarchy-shell shell ping` checks that a shell is running. If none is (nobody is logged in to the desktop), the role prints a note and skips enabling; the next run with a session enables the plugins.
2. `omarchy-shell shell rescanPlugins` makes the shell see newly copied plugin folders.
3. `omarchy plugin enable <id> --section {{ plugins_bar_section }}` runs only for a plugin that is not enabled yet, so a widget you move or disable later stays that way.

### Updating plugins

A running shell keeps the code of a plugin it has already loaded. On picon, a changed `BarWidget.qml` was logged as "Local plugin changed" and the widget was rebuilt, both by the shell's file watcher and by `omarchy-shell shell reloadPlugins`, but still from the old code. Only a restarted shell loaded the new file.

So when a copy task changed a plugin file, the handler `Restart Omarchy shell` runs `omarchy-restart-shell` at the end of the play. It works from an SSH session: the bar and wallpaper are covered by a still image for a moment and come back with the new plugin code. The handler is skipped when no shell is running and is refused by `omarchy-restart-shell` while the session is locked. Neither fails the play: a refused restart prints a note, and running `omarchy-restart-shell` on the desktop later loads the new code.

To load changed plugin files by hand, for example after copying them yourself:

```bash
omarchy-restart-shell
```

## Variables

| Variable              | Default                                            | Purpose                                                 |
|-----------------------|----------------------------------------------------|---------------------------------------------------------|
| `plugins_dir`         | `/home/{{ default_user }}/.config/omarchy/plugins` | Where the shell looks for user plugins                  |
| `plugins_ids`         | all four plugins                                   | Plugins to enable                                       |
| `plugins_bar_section` | `right`                                            | Bar section a plugin is put in when it is first enabled |

## Useful commands

```bash
omarchy plugin list                                         # state of all plugins
omarchy bar move sommerfeld-io.github --section right --index 0
omarchy plugin disable sommerfeld-io.grafana-alerts
omarchy plugin validate ~/.config/omarchy/plugins/sommerfeld-io.github
omarchy agent look plugin ~/.config/omarchy/plugins/sommerfeld-io.github --set authState=out
```

## Requirements

- Minimum Ansible version: `2.22.0` (`min_ansible_version` in `meta/main.yml`)
