# Ansible Playbook - Omarchy Customizations

This Ansible playbook applies the Omarchy specific roles to the [Omarchy](../../nodes/omarchy-workstations/index.md) workstations. The roles come from the [ansible-roles-collection](https://github.com/sommerfeld-io/ansible-roles-collection), so they can be used outside the homelab, too.

It is imported at the end of the [desktop playbook](./desktop.md). Run it on its own with `task homelab:ansible:omarchy:customizations`, e.g. after changing a keybinding or a shell plugin. On its own it takes no snapshot; run the [Omarchy Snapshot Create playbook](./omarchy-snapshot-create.md) first if you want one.

## What it does

It runs these roles on all hosts of the `omarchy` inventory group:

- **Monitor layout**: [omarchy-monitor-config](https://github.com/sommerfeld-io/ansible-roles-collection/blob/main/omarchy-monitor-config/README.md) arranges the screens in Hyprland
- **Customizations**: [omarchy-customizations](https://github.com/sommerfeld-io/ansible-roles-collection/blob/main/omarchy-customizations/README.md) sets up the GitHub theme, keybindings, default browser, Waybar workspaces, file manager and clock format
- **Shell plugins**: [omarchy-plugins](https://github.com/sommerfeld-io/ansible-roles-collection/blob/main/omarchy-plugins/README.md) installs and enables the bar widgets for Grafana alerts, GitHub, Docker and system load

The plugins use `gh`, `gcx` and `docker`, which the desktop playbook installs. Run the desktop playbook at least once before running this playbook on its own.
