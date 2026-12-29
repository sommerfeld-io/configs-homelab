# Role: Grafana Cloud / Alloy

This role deploys and configures Grafana Alloy to collect telemetry data and push it to Grafana Cloud. Alloy is installed as a native system service and runs on port `12345`.

Supports Debian (via the official Grafana APT repository, package/service/user `alloy`) and Arch Linux (service/user `grafana-alloy`, binary from Grafana's GitHub release, see [Arch Linux](#arch-linux)). OS-specific names are resolved automatically at the start of `tasks/main.yml`.

All sensitive credentials are stored in an encrypted Ansible Vault file. The vault file is safe to commit to the repository.

A cron job of `default_user` checks every 5 minutes whether the Alloy service is active and starts it with `sudo systemctl start <service>` if not. The role writes `/etc/sudoers.d/alloy-watchdog`, which lets `default_user` run exactly `/usr/bin/systemctl start <service>` (`grafana-alloy` on Arch, `alloy` on Debian) as root without a password; no other command is allowed without a password. Without that file the job fails with `sudo: a password is required`.

## Arch Linux

The `grafana-alloy` package from Arch's `extra` repo is built with a plain `go build`. It lacks the embedded Beyla binary (`make download-beyla` in the Alloy build) and the build tag `promtail_journal_enabled`. With it, `beyla.ebpf.integrations_beyla` stays unhealthy (log: ``failed to load Beyla binary`` with ``embedded Beyla binary unavailable (run `make download-beyla`): open binaries/amd64/beyla: file does not exist``, which fires the `UnhealthyComponents` alert), and every `loki.source.journal` logs `loki.source.journal is not enabled` and ships nothing.

So on Arch the role:

- keeps the `grafana-alloy` package for its user/group, systemd unit, sysusers/tmpfiles entries and `/var/lib/grafana-alloy`,
- resolves `alloy_version` (default `latest`: the newest stable release from the GitHub API, pre-releases excluded; or a pinned version such as `1.22.0`),
- downloads `alloy-linux-<arch>.zip` of that release from <https://github.com/grafana/alloy/releases>, checked against the release's `SHA256SUMS`, and extracts it to `/opt/alloy/v<version>/`. It downloads only when that version's binary is not there yet, so a run without a new release downloads nothing. Older `/opt/alloy/v*` directories are removed,
- installs the binary to `/usr/local/bin/alloy` (pacman never writes there) and restarts Alloy when it changed,
- symlinks `/usr/bin/alloy` to `/usr/local/bin/alloy`, so the `alloy` command runs the official build,
- replaces `ExecStart` in the systemd override (`/etc/systemd/system/grafana-alloy.service.d/override.conf`) with the packaged line pointing at `/usr/local/bin/alloy`,
- sets `RestartSec=5s` in the same override. At boot Alloy exits until DNS resolves the `remotecfg` host; with the default 100 ms, 5 failed starts fell within systemd's 10 s start limit and the unit stayed in `start-limit-hit`.

`alloy --version` of the official build shows `branch: HEAD`, a short revision and `tags: gore2regex,netgo,embedalloyui,promtail_journal_enabled`. The Arch package shows an empty branch, `build user: archlinux` and `tags: unknown`. With `latest`, each run of the role installs a new release once GitHub publishes it. Debian hosts upgrade to the newest version in Grafana's APT repository on each run; `alloy_version` does not apply there.

## Beyla

The fleet config always contains `beyla.ebpf "integrations_beyla"` and the components only it feeds: `otelcol.exporter.prometheus "beyla_converter"`, `prometheus.relabel "beyla_metrics"`, `otelcol.exporter.otlp "grafana_cloud_tempo"` and `otelcol.auth.basic "grafana_cloud_tempo"`. The config is a static file and Alloy's config language has no conditionals, so a host cannot drop them. Every fleet host needs an Alloy binary with a working Beyla (on Arch the official release binary, see [Arch Linux](#arch-linux)).

## Labels

Every series and log line leaving a node carries the label `environment`, set as `external_labels` on `prometheus.remote_write` and `loki.write`. The fleet config `files/config.alloy` writes `environment = "homelab"` directly. It tells homelab nodes apart from the DigitalOcean droplet, whose own Alloy config (`configs-cloud/digital-ocean/ansible/files/alloy/config.alloy`, selected with `alloy_config_file`) writes `environment = "digital-ocean"` and reads `stage` with `sys.env("ALLOY_STAGE")`. When `alloy_stage` is set (the DigitalOcean inventory sets it), the role writes `ALLOY_STAGE=<alloy_stage>` to the environment file. The homelab has no `stage` label.

## Wi-Fi Metrics

The fleet config turns on the node_exporter `wifi` collector (`enable_collectors = ["wifi"]` in `prometheus.exporter.unix "integrations_node_exporter"`). It is off by default upstream. The DigitalOcean config does not turn it on; the verify of the cloud `alloy` Molecule scenario (`configs-cloud/digital-ocean/tests/molecule/alloy/`) fails when the deployed cloud config contains `wifi`.

The collector reads the Wi-Fi interface and its access-point connection through the kernel's nl80211 netlink interface. No `iw` or `wireless-tools` package is needed, and the role needs no change for it. When pi4-0002 logged "no supported wireless tool installed" and Grafana Cloud suggested installing `iw` or `wireless-tools`, the missing piece was this collector, not a package.

Every station series carries the labels `device` (the interface, e.g. `wlan0`) and `mac_address` (the access point the node is connected to). When a node roams to another access point, its series continue under a new `mac_address`, so queries per node aggregate by `instance` and `device`. Among others, the collector sends:

| Metric                                        | Meaning                                                      |
|-----------------------------------------------|--------------------------------------------------------------|
| `node_wifi_station_signal_dbm`                | Signal strength of the connection to the access point        |
| `node_wifi_station_receive_bits_per_second`   | Receive bitrate                                              |
| `node_wifi_station_transmit_bits_per_second`  | Transmit bitrate                                             |
| `node_wifi_station_transmit_retries_total`    | Transmit retries                                             |
| `node_wifi_station_transmit_failed_total`     | Failed transmits                                             |
| `node_wifi_station_beacon_loss_total`         | Beacons from the access point that were missed               |
| `node_wifi_station_connected_seconds_total`   | Time connected to the access point, resets on a reconnect    |
| `node_wifi_station_info`                      | Labels `device`, `ssid`, `bssid` and `mode`, value `1`       |
| `node_wifi_interface_frequency_hertz`         | Channel frequency of the interface                           |

The SSID and the access points' MAC addresses (`bssid`, `mac_address`) are sent to Grafana Cloud as labels. This is on purpose: `prometheus.relabel "integrations_node_exporter"` neither drops nor hashes them, and the dashboard Network / Fritz!Box + Wifi + Pi-hole shows the SSID and BSSID. Each roam to another access point starts a new set of station series under the new `mac_address` and `bssid`.

A node without a Wi-Fi interface sends no `node_wifi_*` series. A failing collector logs `collector failed` with `collector=wifi` at level `error` in the Alloy log (systemd journal, also in Loki). When the kernel has no nl80211 (no Wi-Fi driver loaded) or access is denied, the collector returns no data instead and logs only at debug level.

`alloy validate` (and so `task lint`) accepts an unknown collector name, and Alloy then skips it without an error. To check on a node that the collector runs, read its scrape status there; `node_scrape_collector_*` is dropped before it is sent to Grafana Cloud. `node_scrape_collector_success{collector="wifi"} 1` means it read nl80211; `0` without an error log means no nl80211 or no permission:

```bash
curl -s localhost:12345/api/v0/component/prometheus.exporter.unix.integrations_node_exporter/metrics | grep -E 'collector="wifi"|^node_wifi_'
```

## Blackbox Probes

The fleet config scrapes a blackbox exporter as job `integrations/blackbox-exporter`. It finds the container by its name `blackbox-exporter` with Docker discovery, so only the host that runs it (`pi5-0004`) sends series; every other host has an empty target list and sends nothing, not even `up=0`. The probe targets are in `files/config.alloy`, one `discovery.relabel "blackbox_pihole_*"` or `"blackbox_repeater_*"` per target. The label `instance` is the probing host, `probe` the short name of the probe and `target` the probed address. See the role `raspi/blackbox-exporter` for the probes and their modules.

## Restarts

Alloy restarts through the `Restart Alloy` handler (with a systemd daemon reload), only when the Debian package, the config, the environment file, the systemd override, the GitHub token file, the binary capabilities or the docker group membership changed. A second run with nothing changed restarts nothing.

## Environments

There is one Alloy installer for the apartment (every fleet node, one shared config) and the DigitalOcean droplets. Two variables tell them apart:

- `alloy_config_file` selects the config, copied with `ansible.builtin.copy` to `config.alloy`. The default is this role's `files/config.alloy`. The DigitalOcean playbook sets it to `configs-cloud/digital-ocean/ansible/files/alloy/config.alloy`. Both are static Alloy files with no Jinja: `docker-compose.yml` validates them with `lint-alloy-homelab` and `lint-alloy-cloud` (part of `task lint` and the pipeline), and `task fmt` (which `task lint` runs first, so also the `lint-repo` pre-commit hook) formats every `*.alloy` file with `alloy fmt -w`.
- `alloy_fleet_extras` (default `true`) gates the GitHub token file (`github.token`), the eBPF capabilities on the Alloy binary and the `AmbientCapabilities`/`CapabilityBoundingSet` lines in the systemd override. With `false`, a host that already has them loses them: the token file is deleted, `setcap -r` clears the binary capabilities, and the override is rewritten without the capability lines. It also gates the line `GITHUB_TOKEN_FILE=<config dir>/github.token` in the environment file (`/etc/alloy/github.token` on Debian, `/etc/grafana-alloy/github.token` on Arch); the fleet config reads the token path with `sys.env("GITHUB_TOKEN_FILE")`, the only value in it that differs between hosts. Only use `false` together with a config that needs none of these: the default fleet config reads the token file and runs `beyla.ebpf`, so Alloy breaks with `false` and the fleet config.

A relative `alloy_config_file` resolves against this role's `files/` folder; callers outside the role pass an absolute path (the DigitalOcean playbook uses `{{ playbook_dir }}/../files/alloy/config.alloy`).

## Required Variables

| Variable             | Description                                                                                              |
|----------------------|----------------------------------------------------------------------------------------------------------|
| `default_user`       | The user to install and configure for (typically the logged-in user)                                     |
| `alloy_stage`        | Optional. Written as `ALLOY_STAGE` to the environment file when set (DigitalOcean inventory), no default |
| `alloy_config_file`  | Optional. Config copied to `config.alloy`, default `config.alloy` (the static fleet config)              |
| `alloy_fleet_extras` | Optional. Fleet-only extras, default `true`; `false` removes them (see Environments)                     |
| `alloy_version`      | Optional. Official Alloy release installed on Arch, default `latest` (see Arch Linux)                    |

The following sensitive variables are defined in `configs-homelab/ansible/vars/grafana-vault.yml` (encrypted with Ansible Vault):

| Variable                        | Description                                                                                     |
|---------------------------------|-------------------------------------------------------------------------------------------------|
| `grafana_com_url`               | The URL of the Grafana Instance (the one you access from the browser)                           |
| `grafana_cloud_api_key`         | Grafana Cloud API key for authentication                                                        |
| `grafana_cloud_prometheus_user` | Prometheus user ID for metrics push                                                             |
| `grafana_cloud_loki_user`       | Loki user ID for logs push                                                                      |
| `grafana_cloud_tempo_url`       | The URL to the Tempo datasource                                                                 |
| `grafana_cloud_tempo_user`      | The user of the Tempo datasource                                                                |
| `grafana_cloud_tempo_api_key`   | Scopes: `metrics:write`, `logs:write`, `traces:write`, `profiles:write`,`fleet-management:read` |

See <https://grafana.com/orgs/sommerfeldio/access-policies> for an overview of all tokens.

<!-- ## What data is sent to Grafana Cloud as defined in `config.alloy`?

### Collected and sent to Grafana Cloud

| Integration                       | What is sent                                                                              |
|-----------------------------------|-------------------------------------------------------------------------------------------|
| **Node Exporter** (metrics)       | Host metrics (CPU, memory, disk, network), virtual FS and interfaces excluded             |
| **Alloy health** (metrics)        | Curated Alloy self-monitoring metrics (state, WAL, transport, resource usage)             |
| **Alloy logs** (logs)             | Alloy log output with extracted `level` label                                             |
| **systemd journal** (logs)        | Journal entries from the last 12h with `unit`, `boot_id`, `transport`, and `level` labels |
| **GitHub** (metrics)              | Repo and rate-limit metrics for orgs/users (only configured `github_*` and `up` metrics)  |
| **Beyla eBPF** (metrics + traces) | Auto-instrumented HTTP/HTTPS metrics and traces for configured ports                      |
| **Docker container logs** (logs)  | stdout/stderr logs from running containers with `container`, `instance`, and `job` labels |
| **cAdvisor** (metrics)            | Curated `container_*` and `machine_*` metrics from `localhost:9110`                       |
| **Ollama** (metrics)              | Metrics from `localhost:9180` - unavailable nodes only report `up=0`                      |

### Explicitly dropped / not sent

| Integration                 | What is dropped                                                              |
|-----------------------------|------------------------------------------------------------------------------|
| **Node Exporter** (metrics) | `node_scrape_collector_.+` metrics (internal scrape bookkeeping)             |
| **Docker logs** (logs)      | VS Code dev containers and short-lived linter containers                     |
| **cAdvisor** (metrics)      | VS Code dev containers, linter containers, and non-allow-listed metric names | -->

## Requirements

- Minimum Ansible version: `2.22.0` (`min_ansible_version` in `meta/main.yml`)
