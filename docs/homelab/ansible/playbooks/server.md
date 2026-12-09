# Ansible Playbook - Server

This Ansible playbook performs comprehensive setup and configuration of server nodes in the home lab environment.

The playbook handles both system-level configuration requiring elevated privileges and user-specific customizations to create a standardized, secure, and productive environment.

## What it does

- **ClamAV Removal**: Uninstalls ClamAV and removes its services, configuration, signature database, logs and `clamav` user (`tasks/uninstall-clamav.yml`). ClamAV is no longer installed on any host
- **Security Hardening**: Applies security configurations and hardening measures to protect the system
- **Shell Enhancement**: Sets up improved Bash configurations
- **Virtualization Support**: Enables virtualization capabilities for running virtual machines and containers
- **Task Automation**: Installs utilities for simplified task execution and sets up automated cron jobs
- **File System Management**: Creates standardized directory structures and file system configurations
- **Package Management**: Installs essential system packages and Ubuntu-specific software repositories
- **Grafana Cloud CLI**: Installs [`gcx`](https://github.com/grafana/gcx) system-wide to `/usr/local/bin` (`gcx` role from `ansible-roles-collection`). Credentials and `gcx login` are left to the user
- **AI User**: Creates a dedicated `cylon` user for AI agents on the `ubuntu_server` nodes. It gets its own SSH keypair, the same directory structure (`~/work`, repo folders etc.) and the same Bash, Git, Node, Atuin, Taskfile, Claude Code and GitHub Copilot CLI setup as `{{ default_user }}`, and membership in the `docker` group. It shares the Git config and identity of `{{ default_user }}` for local Git work only: its SSH key is not registered anywhere, so it cannot push or pull. It is deliberately left out of the [SSH Trust](ssh-trust.md) pairs, so its key is not authorized on any other node or DigitalOcean droplet. Note that the `docker` group makes the user effectively root on the node, so this blocks accidental SSH access, not a determined attempt
- **Caprica Nightly Shutdown**: Adds a `{{ default_user }}` cron job on `caprica.fritz.box` that shuts the node down every night at 02:00

The playbook targets server workstations to establish a complete, standardized development and administrative environment suitable for home lab operations.
