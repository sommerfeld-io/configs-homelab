# Runbook - Pi-hole

Pi-hole runs as a Docker Compose service on `pi4-0002.fritz.box`, deployed by the [RasPi / Pi-hole](../../homelab/ansible/roles/raspi/pihole.md) Ansible role. Use this runbook when Pi-hole is not resolving DNS queries or the container is otherwise not up and running.

## Todo

- [ ] SSH into `pi4-0002.fritz.box`
- [ ] `cd /opt/pihole`
- [ ] Inspect the container state with `docker ps`
- [ ] Inspect recent logs with `docker compose logs`
- [ ] Stop the stack with `docker compose down`
- [ ] Start the stack with `docker compose up -d`
- [ ] Confirm Pi-hole is resolving DNS queries again

## Alternative: metrics and logs in Grafana

Metrics and logs can also be inspected without SSH access, via Grafana Cloud:

- [Network dashboard](https://sommerfeldio.grafana.net/d/000000013?from=now-6h&to=now&timezone=browser), tab "Pi-hole Container": container health, resource usage and logs
- The same dashboard, tab "Overview", row "Pi-hole HTTP & DNS Status": probes of Pi-hole from `pi5-0004` ([RasPi / Blackbox Exporter](../../homelab/ansible/roles/raspi/blackbox-exporter.md)). Read the probe status like this:

| HTTP by name | HTTP by IP (cable) | HTTP by IP (Wi-Fi) | DNS blocking | Look at                                                                                 |
|--------------|--------------------|--------------------|--------------|-----------------------------------------------------------------------------------------|
| Down         | Down               | Down               | Down         | `pi4-0002` itself or the Pi-hole container. Also check that `pi5-0004` itself is online |
| Up or Down   | Down               | Up                 | Down         | The cable connection of `pi4-0002`: cable, switch, repeater, and the cable IP           |
| Up or Down   | Up                 | Down               | Up           | The Wi-Fi connection of `pi4-0002`; DNS and ad blocking still work                      |
| Down         | Up                 | Up                 | Up           | Name resolution of `pi4-0002.fritz.box` at the FRITZ!Box                                |
| Up           | Up                 | Up                 | Down         | Pi-hole's DNS, or blocking switched off                                                 |
| Down         | Down               | Down               | Up           | Pi-hole's web server; DNS and ad blocking still work                                    |
| No data      | No data            | No data            | No data      | The blackbox exporter, `pi5-0004`, or its connection to Grafana Cloud                   |

DNS blocking is probed on the cable IP `192.168.178.40` only, because the FRITZ!Box uses that address. "HTTP by name" depends on which of the two addresses the FRITZ!Box returns for the name.

- [Pi-hole Network Stability](https://sommerfeldio.grafana.net/d/pihole-network-stability) shows the same probes with separate charts for the cable IP and the Wi-Fi IP `192.168.178.22`
- The network dashboard, tab "Fritz!Box Repeater Status", shows whether the repeater failed at the same time

- Explore, with datasource `grafanacloud-sommerfeldio-logs` and query:

```logql
{service_name="pihole"}
```

- DNS metrics and the per-query log are in the dashboard's tab "Pi-hole DNS". The query log alone, in Explore:

```logql
{job="integrations/pihole-queries"}
```

## Alternative: re-run the Ansible role

Instead of manually restarting the container on the node, re-apply the [`raspi` playbook](../../homelab/ansible/playbooks/raspi.md) from this repo, which re-deploys the compose file and (re-)starts the stack:

```bash
task homelab:ansible:raspi
```
