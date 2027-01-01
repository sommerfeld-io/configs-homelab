# Ansible Playbook - Cleanup

This Ansible playbook performs comprehensive system maintenance across Ubuntu desktop workstations and Raspberry Pi nodes in the home lab infrastructure. The playbook removes unnecessary files, cleans up Docker resources, and eliminates outdated Vagrant images to free up disk space and maintain optimal system performance.

## What it does

- **Docker Cleanup**: Removes build caches, stopped containers, unused networks, dangling images, and orphaned volumes
- **Temporary File Cleanup**: Deletes installer files, scripts, and archives from tmp directories
- **Vagrant Maintenance**: Prunes stale Vagrant box images on Ubuntu desktop systems
- **Junk File Removal**: Identifies and removes unwanted directories like `System Volume Information` from user home directories

The playbook targets both Ubuntu desktop workstations and Raspberry Pi nodes.

## Fantasy Hockey Cleanup

The fantasy hockey app moved from `pi4-0002` to the DigitalOcean droplet (see [Deployment](../../../cloud/digital-ocean/deployment.md)). A cleanup play in `cleanup.yml` removes the old deployment from `pi4-0002`: it fails when containers run there that belong neither to the `fantasy-hockey` project nor to the fleet (`cadvisor`, play variable `fantasy_hockey_pi_fleet_containers`), then stops the stack and deletes `/opt/fantasy-hockey` without a backup. The play is tagged `never`, so `task homelab:ansible:cleanup` and `task homelab:ansible:all` skip it. Run it once, after the app is verified on the droplet. The task limits the run to `pi4-0002`:

```bash
task homelab:ansible:cleanup:fantasy-hockey
```
