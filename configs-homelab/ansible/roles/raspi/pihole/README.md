# Role: RasPi / Pi-hole

This role deploys [Pi-hole](https://pi-hole.net) as a Docker Compose service, providing network-wide ad blocking and DNS resolution for the home lab. See the [`pi-hole/docker-pi-hole`](https://github.com/pi-hole/docker-pi-hole/blob/master/README.md) documentation for the full set of available configuration options.

The compose file is copied to `{{ pihole_path }}` and the container is brought up with `pull: missing` so the image is only pulled when not already present.

Before the stack starts, the role frees host port 53 by disabling `systemd-resolved`'s DNS stub listener (`DNSStubListener=no` in `/etc/systemd/resolved.conf`) and re-pointing `/etc/resolv.conf` at the non-stub resolver — otherwise Pi-hole fails to bind port 53 with "address already in use". This is persistent across reboots since it's a config file change, not a runtime toggle.

Pi-hole's DNS rate limiting is disabled (`FTLCONF_dns_rateLimit_count: 0`). All clients reach Pi-hole through the FRITZ!Box gateway (`192.168.178.1`), so Pi-hole sees the router as its only client, and a per-client rate limit would answer the whole network with `REFUSED` once it trips. Pi-hole has no per-client exemption for rate limiting, so a global switch-off is the only option. The router is deliberately not exempted from blocklists, because that would turn ad blocking off for every client.

## Metrics: pihole-exporter

The compose file also runs [`ekofr/pihole-exporter`](https://github.com/eko/pihole-exporter) (pinned release, Pi-hole v6 API) as the service `pihole-exporter`. It reaches Pi-hole by its compose service name (`PIHOLE_HOSTNAME: pihole`, port `80` inside the container) and logs in with the same password as the web interface (`FTLCONF_webserver_api_password`). It publishes `/metrics` on port `9617`; the role waits for that endpoint and asserts it serves `pihole_status`.

The fleet-wide Alloy (`configs-homelab/ansible/roles/grafana-cloud/alloy`, static `files/config.alloy`) scrapes it as job `integrations/pihole-exporter`. Alloy finds the exporter with Docker discovery by the container name `pihole-exporter`, so only the host that runs it scrapes it; other hosts send no series for this job, not even `up=0`. Metrics include `pihole_status` (blocking on/off), `pihole_dns_queries_today`, `pihole_ads_blocked_today`, `pihole_ads_percentage_today`, `pihole_queries_last_10min`, `pihole_ads_last_10min`, `pihole_queries_forwarded`, `pihole_queries_cached`, `pihole_querytypes`, `pihole_reply`, `pihole_unique_clients` and `pihole_top_sources` (full list in the exporter README).

## Query Log: pihole.log in Loki

Query logging is on (`FTLCONF_dns_queryLogging: 'true'`, also Pi-hole v6's default). `/var/log/pihole` is bind-mounted to `{{ pihole_path }}/logs` on the host, so the fleet Alloy tails `pihole.log` from there. Logs written before the bind mount stayed in the old container and are gone.

FTL runs as the image's `pihole` user (uid/gid `1000`) and writes its logs with mode `0640`; Pi-hole's logrotate re-creates `pihole.log` every night at midnight with `create 640 pihole pihole`. The role creates the directory owned by `1000:1000`, installs `acl` and sets a default ACL `user:alloy:r` on it, so every new file in it, including each re-created `pihole.log`, is readable by the `alloy` user without adding `alloy` to a group. The `alloy` user must exist before the role runs: run `configs-homelab/ansible/playbooks/grafana-agents.yml` on a new host first.

Alloy ships the lines as job `integrations/pihole-queries` with `service_name="pihole-queries"` (so `{service_name="pihole"}` stays the container output). The label `action` holds the line type (`query`, `reply`, `cached`, `cached-stale`, `forwarded`, `gravity blocked`, `regex blocked`, `exactly blocked`, `special domain`, `config`, `/etc/hosts`). The domain, the query type and the address after `from`/`to`/`is` (client for `query`, upstream for `forwarded`, answer otherwise) are structured metadata `domain`, `qtype` and `target`, not labels. On 2026-12-16 `pihole.log` had about 448,000 lines.

```logql
{job="integrations/pihole-queries", action="gravity blocked"}
```

**Clients:** in the query log every client shows as `192.168.178.1` (the FRITZ!Box) or `127.0.0.1`, see the rate-limit section above. Per-client panels and `pihole_unique_clients` therefore cannot tell devices apart, and cannot show a device that bypasses Pi-hole, until the FRITZ!Box hands out Pi-hole as DNS server to the clients directly.

## Verifying

On `pi4-0002.fritz.box`:

```bash
curl -s localhost:9617/metrics | grep ^pihole_
ls -l /opt/pihole/logs/
sudo -u alloy head -1 /opt/pihole/logs/pihole.log
```

In Grafana Explore: `up{job="integrations/pihole-exporter"}` is `1` for `pi4-0002` only, and `{job="integrations/pihole-queries"}` returns lines. The [Pi-hole dashboard](https://sommerfeldio.grafana.net/d/services-pihole-overview/services-pi-hole-overview) shows both in its tab DNS.

## Default Variables

| Variable            | Default       | Description                             |
|---------------------|---------------|-----------------------------------------|
| `pihole_path` | `/opt/pihole` | Path where the compose file is deployed |

## Required Variables

| Variable       | Description                                                          |
|----------------|----------------------------------------------------------------------|
| `default_user` | The user that owns the deploy directory and compose file on the node |

## Requirements

- Minimum Ansible version: `2.22.0` (`min_ansible_version` in `meta/main.yml`)
