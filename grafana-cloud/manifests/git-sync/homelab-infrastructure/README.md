# Grafana Cloud Manifests - Homelab Infrastructure

This directory is the Grafana Cloud folder `homelab-infrastructure`. It holds the dashboards for the homelab nodes, the containers running on them and the network.

The network dashboard is "Network / Wifi & Fritz!Box" (`network-wi-fi-and-router.json`). Its tabs "Fritz!Box Status" and "Fritz!Box Details" show the router, and its tab "Wi-Fi" shows the Wi-Fi link quality of every homelab node with a Wi-Fi interface. The Wi-Fi tab is documented in `docs/grafana-cloud/wifi.md`.

Like everything in [`git-sync/`](../README.md), the dashboard manifests are owned by Grafana Cloud's Git Sync.
