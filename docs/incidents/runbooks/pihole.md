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

- [Pi-hole overview dashboard](https://sommerfeldio.grafana.net/d/services-pihole-overview/services-pi-hole-overview?from=now-6h&to=now&timezone=browser)
- [Network dashboard](https://sommerfeldio.grafana.net/d/000000013), tab "Fritz!Box Status", row "Pi-hole HTTP & DNS Status": probes of Pi-hole from `pi5-0004` ([RasPi / Blackbox Exporter](../../homelab/ansible/roles/raspi/blackbox-exporter.md)). Read the probe status like this:

| HTTP by name | HTTP by IP | DNS blocking | Look at                                                                                                        |
|--------------|------------|--------------|----------------------------------------------------------------------------------------------------------------|
| Down         | Down       | Down         | `pi4-0002` itself, its Wi-Fi connection, or the Pi-hole container. Also check that `pi5-0004` itself is online |
| Down         | Up         | Up           | Name resolution of `pi4-0002.fritz.box` at the FRITZ!Box                                                       |
| Up           | Up         | Down         | Pi-hole's DNS, or blocking switched off                                                                        |
| Down         | Down       | Up           | Pi-hole's web server; DNS and ad blocking still work                                                           |
| No data      | No data    | No data      | The blackbox exporter, `pi5-0004`, or its connection to Grafana Cloud                                          |

- Explore, with datasource `grafanacloud-sommerfeldio-logs` and query:

```logql
{service_name="pihole"}
```

- DNS metrics and the per-query log are in the dashboard's tab DNS. The query log alone, in Explore:

```logql
{job="integrations/pihole-queries"}
```

## Alternative: re-run the Ansible role

Instead of manually restarting the container on the node, re-apply the [`raspi` playbook](../../homelab/ansible/playbooks/raspi.md) from this repo, which re-deploys the compose file and (re-)starts the stack:

```bash
task homelab:ansible:raspi
```
