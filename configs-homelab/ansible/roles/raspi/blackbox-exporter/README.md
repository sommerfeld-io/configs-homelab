# Role: RasPi / Blackbox Exporter

This role deploys the [Prometheus blackbox exporter](https://github.com/prometheus/blackbox_exporter) as a Docker Compose service on `rpi5`. It checks whether [Pi-hole](https://pi-hole.net) on the same node answers over HTTP and whether its DNS still blocks ads. It also checks whether the FRITZ!Repeater answers over HTTP.

The exporter runs on the same node as Pi-hole. A probe of the node's own IP addresses never crosses the network, so the Pi-hole probes can stay green while `rpi5` is unreachable for everyone else. The probe of the repeater does cross the network.

`files/docker-compose.yml` and `files/blackbox.yml` are plain, static files (no Ansible templating) copied to `{{ raspi_blackbox_exporter_path }}`. The stack restarts when one of them changed. The role checks that the exporter itself serves metrics, not that Pi-hole is up, so a Pi-hole outage does not fail the deployment.

## Overview

```kroki-mermaid
%%{init: {"htmlLabels": false, "flowchart": {"htmlLabels": false}, "theme": "base", "themeVariables": {"fontFamily": "Arial, sans-serif", "fontSize": "16px", "primaryColor": "#dbe9f4", "primaryTextColor": "#1b1b1b", "primaryBorderColor": "#5b8db8", "lineColor": "#8a8a8a", "clusterBkg": "#f4f4f4", "clusterBorder": "#8a8a8a", "titleColor": "#1b1b1b", "edgeLabelBackground": "#ffffff"}}}%%
flowchart TB
    subgraph pi5["rpi5"]
        alloy["Grafana Alloy"]
        blackbox["Blackbox exporter<br/>port 9115"]
    end

    router["FRITZ!Box<br/>name resolution"]

    subgraph pi4["pi4-0002"]
        web["Pi-hole admin<br/>port 80"]
        dns["Pi-hole DNS<br/>port 53"]
    end

    repeater["FRITZ!Repeater<br/>web interface"]

    subgraph cloud["Grafana Cloud"]
        prom["Prometheus"]
        dashboard["Dashboard<br/>Network / Fritz!Box + Wifi + Pi-hole"]
    end

    alloy -->|"scrapes /probe<br/>every 30s"| blackbox
    blackbox -.->|"name lookup<br/>for http-name"| router
    blackbox -->|"http-name<br/>HTTP by name"| web
    blackbox -->|"http-ip-cable<br/>HTTP by cable IP"| web
    blackbox -->|"http-ip<br/>HTTP by Wi-Fi IP"| web
    blackbox -->|"dns-ip<br/>blocked domain,<br/>cable IP"| dns
    blackbox -->|"repeater-http-ip<br/>HTTP by IP"| repeater
    alloy -->|"sends<br/>probe results"| prom
    prom --> dashboard
```

Alloy starts each probe: it asks the exporter on the same node to probe one target, reads the result from the answer and sends it to Grafana Cloud. The exporter itself sends nothing to Grafana Cloud.

## Probes

`files/blackbox.yml` defines how to probe (the modules). What to probe is set in the fleet-wide Alloy config (`configs-homelab/ansible/roles/grafana-cloud/alloy`, `files/config.alloy`), which scrapes the exporter every 30 seconds as job `integrations/blackbox-exporter`:

| Label `probe`      | Target                                 | Module                | Succeeds when                                                     |
|--------------------|----------------------------------------|-----------------------|-------------------------------------------------------------------|
| `http-name`        | `http://rpi5.fritz.box/admin/`         | `http_2xx`            | the admin page answers with 2xx after redirects                   |
| `http-ip-cable`    | `http://192.168.178.20/admin/` (cable) | `http_2xx`            | same, without name resolution                                     |
| `http-ip`          | `http://192.168.178.22/admin/` (Wi-Fi) | `http_2xx`            | same, on the Wi-Fi IP                                             |
| `dns-ip`           | `192.168.178.20:53` (cable)            | `dns_pihole_blocking` | the A record of the blocked domain `doubleclick.net` is `0.0.0.0` |
| `repeater-http-ip` | `http://192.168.178.35/` (repeater)    | `http_2xx`            | the web interface of the repeater answers with 2xx                |

The probe `http-ip` still uses `192.168.178.22`, the Wi-Fi address of `pi4-0002`, where Pi-hole ran before. Until it is changed to the Wi-Fi address of `rpi5`, it does not show the state of Pi-hole on `rpi5`.

The FRITZ!Box uses Pi-hole by its cable IP, so `http-ip-cable` and `dns-ip` are closest to what the network depends on. The Wi-Fi IP is probed over HTTP only. Pi-hole answers `/` with `404`, therefore the HTTP probes use `/admin/`. All probes use IPv4.

Alloy finds the exporter with Docker discovery by the container name `blackbox-exporter`. Only the host that runs the container scrapes it; other hosts send no series for this job, not even `up=0`, and log no errors.

The results are shown in the dashboard Network / Fritz!Box + Wifi + Pi-hole, tab "Overview", row "Pi-hole HTTP & DNS Status". The dashboard Pi-hole Network Stability (folder `incidents`) shows the same row with separate charts for the cable IP and the Wi-Fi IP. The results for the repeater are in the tab "Fritz!Box Repeater Status" of the network dashboard.

## Limits

- When the exporter or `rpi5` is down, the series stop instead of dropping to `0`. The dashboard shows a gap, and the uptime percentage does not count that time.
- When `rpi5` itself loses its network connection, the repeater probe fails although the repeater is fine, and the results reach Grafana Cloud late or not at all. Check the tab "Wi-Fi" of the same dashboard for `rpi5`.
- `http-ip` shows whether the Wi-Fi IP answers, not which way the packets took. Both interfaces of the Pi-hole node are in the same subnet, so Linux may answer for the Wi-Fi IP over the cable.
- The repeater is probed by its IP address `192.168.178.35`. When the FRITZ!Box gives it another address, the probe fails although the repeater is fine.
- During a Pi-hole outage `rpi5` may be unable to resolve the Grafana Cloud host names. The results then reach Grafana Cloud late.
- Disabling blocking in Pi-hole on purpose, or allowing `doubleclick.net`, turns the DNS probe red.

## Running the role

```bash
ansible-playbook configs-homelab/ansible/playbooks/raspi.yml --inventory configs-homelab/ansible/hosts.yml --limit rpi5.fritz.box --tags blackbox-exporter --ask-become-pass --ask-vault-pass
```

A new or changed probe target needs `configs-homelab/ansible/playbooks/grafana-agents.yml` instead, because the targets are part of the Alloy config.

## Testing

The Molecule scenario `raspi` runs the real exporter with this role's `blackbox.yml` against a stand-in for Pi-hole:

```bash
task homelab:molecule:test:raspi
```

## Verifying

`probe_success 1` means the probe succeeded:

```bash
curl -s 'http://rpi5.fritz.box:9115/probe?module=http_2xx&target=http://rpi5.fritz.box/admin/' | grep ^probe_success
curl -s 'http://rpi5.fritz.box:9115/probe?module=http_2xx&target=http://192.168.178.20/admin/' | grep ^probe_success
curl -s 'http://rpi5.fritz.box:9115/probe?module=http_2xx&target=http://192.168.178.22/admin/' | grep ^probe_success
curl -s 'http://rpi5.fritz.box:9115/probe?module=http_2xx&target=http://192.168.178.35/' | grep ^probe_success
curl -s 'http://rpi5.fritz.box:9115/probe?module=dns_pihole_blocking&target=192.168.178.20:53' | grep ^probe_success
```

In Grafana Explore, `probe_success{job="integrations/blackbox-exporter"}` returns five series with `instance="rpi5"`.

## Default Variables

| Variable                       | Default                                | Description                             |
|--------------------------------|----------------------------------------|-----------------------------------------|
| `raspi_blackbox_exporter_path` | `/opt/grafana-cloud/blackbox-exporter` | Path where the compose file is deployed |

## Required Variables

| Variable       | Description                                                          |
|----------------|----------------------------------------------------------------------|
| `default_user` | The user that owns the deploy directory and compose file on the node |

## Requirements

- Minimum Ansible version: `2.22.0` (`min_ansible_version` in `meta/main.yml`)
