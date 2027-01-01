# Network Dashboard

The dashboard [Network / Fritz!Box + Wifi + Pi-hole](https://sommerfeldio.grafana.net/d/000000013) shows the home network in seven tabs:

| Tab                       | Answers                                                                          |
|---------------------------|----------------------------------------------------------------------------------|
| Overview                  | Is the internet connection up, and does Pi-hole answer?                          |
| Fritz!Box Status          | How much bandwidth is in use, how is the router doing, which devices are online? |
| Fritz!Box Details         | How good is the cable signal (DOCSIS) behind the internet connection?            |
| Fritz!Box Repeater Status | Is the repeater reachable, and how is it connected to the router?                |
| Wi-Fi                     | How good is the Wi-Fi link of each homelab node, and when did it reconnect?      |
| Pi-hole Container         | Is the Pi-hole container healthy, what does it use, and what does it log?        |
| Pi-hole DNS               | What does Pi-hole answer and block, and which clients use it?                    |

The default time range is the last 2 days, so a problem in one tab can be compared with the other tabs at the same time.

## Where the Data Comes From

```kroki-mermaid
%%{init: {"htmlLabels": false, "flowchart": {"htmlLabels": false}, "theme": "base", "themeVariables": {"fontFamily": "Arial, sans-serif", "fontSize": "16px", "primaryColor": "#dbe9f4", "primaryTextColor": "#1b1b1b", "primaryBorderColor": "#5b8db8", "lineColor": "#8a8a8a", "clusterBkg": "#f4f4f4", "clusterBorder": "#8a8a8a", "titleColor": "#1b1b1b", "edgeLabelBackground": "#ffffff"}}}%%
flowchart TB
    subgraph sources["Exporters"]
        fritz["FRITZ!Box exporter<br/>on rpi5"]
        blackbox["Blackbox exporter<br/>on rpi5"]
        node["node_exporter wifi<br/>on every node"]
        cadvisor["cAdvisor<br/>on rpi5"]
        pihole["pihole-exporter<br/>on rpi5"]
        logs["Pi-hole logs<br/>on rpi5"]
    end

    alloy["Grafana Alloy<br/>on each node"]
    prom["Grafana Cloud<br/>Prometheus"]
    loki["Grafana Cloud<br/>Loki"]

    subgraph dash["Network / Fritz!Box + Wifi + Pi-hole"]
        overview["Tab Overview"]
        status["Tab Fritz!Box<br/>Status"]
        details["Tab Fritz!Box<br/>Details"]
        repeater["Tab Fritz!Box<br/>Repeater Status"]
        wifi["Tab Wi-Fi"]
        container["Tab Pi-hole<br/>Container"]
        dns["Tab Pi-hole<br/>DNS"]
    end

    fritz -->|"gateway_*"| alloy
    blackbox -->|"probe_*"| alloy
    node -->|"node_wifi_*"| alloy
    cadvisor -->|"container_*"| alloy
    pihole -->|"pihole_*"| alloy
    logs --> alloy
    alloy --> prom
    alloy --> loki
    prom -->|"gateway_*<br/>probe_*"| overview
    prom -->|"gateway_*"| status
    prom -->|"gateway_*"| details
    prom -->|"gateway_*<br/>probe_*"| repeater
    prom -->|"node_wifi_*"| wifi
    prom -->|"container_*"| container
    loki --> container
    prom -->|"pihole_*<br/>gateway_*"| dns
    loki --> dns
```

| Series        | Source                                                                                                                                            | Used in                                                                               |
|---------------|---------------------------------------------------------------------------------------------------------------------------------------------------|---------------------------------------------------------------------------------------|
| `gateway_*`   | [FRITZ!Box exporter](../homelab/ansible/roles/raspi/fritz-box-exporter.md) on `rpi5`                                                              | Overview, Fritz!Box Status, Fritz!Box Details, Fritz!Box Repeater Status, Pi-hole DNS |
| `probe_*`     | [Blackbox exporter](../homelab/ansible/roles/raspi/blackbox-exporter.md) on `rpi5`, which probes Pi-hole and the repeater                         | Overview, Fritz!Box Repeater Status                                                   |
| `node_wifi_*` | node_exporter `wifi` collector in the [Alloy role](../homelab/ansible/roles/grafana-cloud/alloy.md), on every homelab node with a Wi-Fi interface | Wi-Fi                                                                                 |
| `container_*` | cAdvisor, deployed by the [Exporters role](../homelab/ansible/roles/grafana-cloud/exporters.md)                                                   | Pi-hole Container                                                                     |
| `pihole_*`    | pihole-exporter on `rpi5`, see the [Pi-hole role](../homelab/ansible/roles/raspi/pihole.md)                                                       | Pi-hole DNS                                                                           |

Of these series, cloud droplets send only `container_*`. The Pi-hole Container tab selects the container by the name `pihole`.

## Where It Lives

The dashboard is the file `grafana-cloud/manifests/git-sync/homelab-infrastructure/network-wi-fi-and-router.json` (schema `dashboard.grafana.app/v2`, uid `000000013`) and is in the Grafana folder `homelab-infrastructure`. The Wi-Fi panels used to be the separate dashboard "Network / Wi-Fi", and the Pi-hole panels the separate dashboard "Services / Pi-hole / Overview". Merging them frees two of the 20 Git Sync resources that Grafana Cloud Free allows.

Git Sync reads the branch `main`, so a change on a feature branch shows up in Grafana Cloud only after the merge. Edits made in the Grafana Cloud UI are written back to this file (see `grafana-cloud/manifests/git-sync/README.md`).

The dropdown "Prometheus Datasource" at the top applies to the tab "Overview" and the three Fritz!Box tabs. The Wi-Fi tab and the Pi-hole tabs always read `grafanacloud-prom` (and `grafanacloud-logs` for logs).

## Tab Overview

| Row                       | Shows                                                                                                                                                                                                |
|---------------------------|------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| Status                    | IP connection, physical link, router model, uptime of the router and of the internet connection; second line: probe status, connection type, availability, response time and outages of the repeater |
| Pi-hole HTTP & DNS Status | Probe status, uptime and average response time for each probe; HTTP status codes and response times of the HTTP probes                                                                               |

The charts "by cable IP" and the DNS charts show the cable IP `192.168.178.20`. The Wi-Fi IP `192.168.178.22` appears only in the three tiles at the top of the row. The dashboard [Pi-hole Network Stability](https://sommerfeldio.grafana.net/d/pihole-network-stability) (`grafana-cloud/manifests/git-sync/incidents/pihole-network-stability.json`) is a copy of this tab with extra HTTP charts for the Wi-Fi IP and without the repeater line. A change to these panels must be made in both dashboards.

The Wi-Fi IP is still the one of `pi4-0002`, where Pi-hole ran before. It must be changed to the Wi-Fi IP of `rpi5` in the Alloy config and in both dashboards.

How to read the Pi-hole probe status is described in the [Pi-hole runbook](../incidents/runbooks/pihole.md).

## Tab Fritz!Box Status

| Row                | Shows                                                                           |
|--------------------|---------------------------------------------------------------------------------|
| Bandwidth Overview | Current download and upload, total traffic, and traffic of the last 24 hours    |
| Bandwidth Trends   | Used bandwidth against the limit of the connection, and traffic per hour        |
| System Health      | CPU temperature, CPU and RAM utilization, and energy consumption of the router  |
| WLAN & Devices     | Number of Wi-Fi clients and of active devices                                   |
| Network Devices    | Every device the router knows, with status, connection type, IP and MAC address |

The "24h Download" and "24h Upload" panels always cover the last day, whatever time range is selected.

## Tab Fritz!Box Details

| Row                     | Shows                                                                                                |
|-------------------------|------------------------------------------------------------------------------------------------------|
| WAN                     | Throughput, traffic totals, uptime of the internet connection, number of connected hosts             |
| DOCSIS — Power          | Downstream and upstream power level per channel, for DOCSIS 3.0 and 3.1                              |
| DOCSIS — Signal Quality | Downstream mean square error (MSE) per channel, the only signal quality value the exporter offers    |
| DOCSIS — Errors         | Downstream errors per channel: correctable (repaired) and uncorrectable (data lost), DOCSIS 3.0 only |

The DOCSIS 3.1 power panels stay empty when the router uses no DOCSIS 3.1 channels.

## Tab Fritz!Box Repeater Status

| Row        | Shows                                                                                                              |
|------------|--------------------------------------------------------------------------------------------------------------------|
| Status     | Probe status, uptime, response time and number of outages; entry of the repeater in the device list of the router  |
| Connection | Probe results of the repeater next to those of Pi-hole; connection type (Wi-Fi or cable) as reported by the router |
| HTTP Probe | HTTP status codes and response times of the repeater web interface                                                 |

The FRITZ!Box exporter reads only the router. Values from inside the repeater, such as its CPU load, traffic, signal strength or number of clients, are not available. The panels select the repeater by its host name `fritz.repeater` and by the probe `repeater-http-ip` (`192.168.178.35`).

## Tab Wi-Fi

| Row        | Panel             | Shows                                                                                              |
|------------|-------------------|----------------------------------------------------------------------------------------------------|
| Connection | Connection        | Table with SSID, BSSID, channel frequency and connected time per node and interface                |
| Connection | Reconnects        | Restarts of the connection time in the selected time range                                         |
| Signal     | Signal strength   | Signal strength in dBm, with lines at -60, -70 and -80 dBm                                         |
| Throughput | Receive bitrate   | Link bitrate of received frames, the rate negotiated with the access point, not the traffic volume |
| Throughput | Transmit bitrate  | Link bitrate of transmitted frames                                                                 |
| Errors     | Transmit retries  | Frames sent again, per second                                                                      |
| Errors     | Transmit failures | Frames not delivered after all retries, per second                                                 |
| Errors     | Beacon loss       | Beacons from the access point the node missed, per second                                          |

| Signal strength | Meaning    |
|-----------------|------------|
| Above -60 dBm   | Good       |
| -60 to -70 dBm  | Fair       |
| -70 to -80 dBm  | Weak       |
| Below -80 dBm   | Unreliable |

While a node is disconnected, its station series stop. The panels then show a gap, not zeros.

### Node Variable

The variable "Node" (`instance`) is defined on the "Wi-Fi" tab, not on the dashboard, because only the Wi-Fi panels use it. It offers every node with `environment="homelab"` that has a `wl*` interface in `node_network_info` (every Wi-Fi interface in the fleet is named `wl*`: `wlan0`, `wlo1`, `wlp9s0`). That series exists independent of the connection, so a node is also offered while it is disconnected. A node without a Wi-Fi interface is not offered. A node with an unused Wi-Fi card (on Ethernet) is offered too, and its panels show "No data". Several nodes or "All" can be selected; every panel then has one line per node and interface.

### Connection Table

The table shows the state at the end of the time range. A node that is disconnected at that time is not listed. After a roam the previous access point is gone with the next scrape, because Alloy marks the old series as stale.

### Reconnects

Reconnects are counted as resets of `node_wifi_station_connected_seconds_total`, which restarts at 0 on every new association.

| Counted                                             | Not counted                                                                                                            |
|-----------------------------------------------------|------------------------------------------------------------------------------------------------------------------------|
| Reconnect to the same access point                  | Switch to a new access point (starts a new series, see BSSID in the table)                                             |
| Node reboot or Wi-Fi driver reload                  | A drop that is still ongoing at the end of the time range                                                              |
| Return to an access point used earlier in the range | Very short drops, when the new connection is already longer at the next scrape than the old one was at the last scrape |

### Roaming

Every station series carries the label `mac_address`, the access point the node is connected to. When a node roams to another access point, its series continue under a new `mac_address`. Every query on a station metric therefore aggregates `by (instance, device)` (`max` for gauges, `sum` of `rate` for counters), so the lines of a node continue across a roam instead of splitting per access point. Every query also filters `environment="homelab"`.

## Tab Pi-hole Container

| Row      | Shows                                                 |
|----------|-------------------------------------------------------|
| Overview | Status, uptime, CPU and memory usage of the container |
| Restarts | Container restarts per interval                       |
| Trends   | CPU, memory, network I/O and filesystem I/O over time |
| Logs     | Logs of the Pi-hole container                         |

The variable "Restart interval" (`restart_interval`) is defined on this tab, not on the dashboard, because only the panel in the row "Restarts" uses it.

## Tab Pi-hole DNS

| Row                    | Shows                                                                                        |
|------------------------|----------------------------------------------------------------------------------------------|
| Blocking               | State of the exporter and of blocking, number of queries and blocked queries, blocklist size |
| Queries                | Queries over time, by type, reply and upstream server                                        |
| Query log              | Log lines by action, top queried and top blocked domains, and the log itself                 |
| Clients / bypass check | Devices the router knows against Pi-hole clients, to find devices that bypass Pi-hole        |
