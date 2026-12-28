# Grafana Cloud Manifests - Homelab Infrastructure

This directory is the Grafana Cloud folder `homelab-infrastructure`. It holds the dashboards for the homelab nodes, the containers running on them and the network.

The network dashboard is "Network / Fritz!Box + Wifi + Pi-hole" (`network-wi-fi-and-router.json`). Its tab "Overview" shows whether the internet connection and Pi-hole are up. Its tabs "Fritz!Box Status" and "Fritz!Box Details" show the router, its tab "Fritz!Box Repeater Status" shows whether the repeater is reachable and how it is connected, and its tab "Wi-Fi" shows the Wi-Fi link quality of every homelab node with a Wi-Fi interface. Its tabs "Pi-hole Container" and "Pi-hole DNS" show the Pi-hole container and its DNS statistics. The dashboard is documented in `docs/grafana-cloud/wifi.md`.

Like everything in [`git-sync/`](../README.md), the dashboard manifests are owned by Grafana Cloud's Git Sync.
