# Ansible Playbook - RasPi

This Ansible playbook configures all Raspberry Pi nodes in the home lab infrastructure with essential system components and services. It establishes a standardized base configuration across all Raspberry Pi devices.

## What it does

- **ClamAV Removal**: Uninstalls ClamAV and removes its services, configuration, signature database, logs and `clamav` user (`tasks/uninstall-clamav.yml`). ClamAV is no longer installed on any host
- **Base System Configuration**: Sets up essential system components including shell environment, filesystem structure, package management, and development tools across all Raspberry Pi nodes
- **Container Platform**: Installs and configures Docker for containerized application deployment on all Pi devices
- **Command Line Enhancement**: Configures improved console experience with Bash customizations
- **Administrative Hub Setup**: Transforms the `admin-pi` into a management center with Ansible automation capabilities for infrastructure orchestration

The playbook targets all Raspberry Pi nodes for base configuration.

Ubuntu's `unattended-upgrades` can hold the package lock for a long time, for example after a boot. The apt tasks wait up to 30 minutes for it (`apt_lock_timeout` in `vars/main.yml`).

## Fantasy Hockey Cleanup

The fantasy hockey app moved from `pi4-0002` to the DigitalOcean droplet (see [Deployment](../../../cloud/digital-ocean/deployment.md)). A cleanup play in `raspi.yml` removes the old deployment from `pi4-0002`: it fails when containers run there that belong neither to the `fantasy-hockey` project nor to the fleet (`cadvisor`, play variable `fantasy_hockey_pi_fleet_containers`), then stops the stack and deletes `/opt/fantasy-hockey` without a backup. The play is tagged `never`, so `task homelab:ansible:raspi` and `task homelab:ansible:all` skip it. Run it once, after the app is verified on the droplet. The task limits the run to `pi4-0002`:

```bash
task homelab:ansible:raspi:fantasy-hockey-cleanup
```

## External Disk Cleanup

The external disks on `pi4-0005` and `pi4-0006` are no longer mounted. The last play of `raspi.yml` unmounts `/mnt/data`, removes its `/etc/fstab` entry and deletes the empty mount point. The data on the disks stays untouched. The play is part of the normal `task homelab:ansible:raspi` run and does nothing once the entry is gone.
