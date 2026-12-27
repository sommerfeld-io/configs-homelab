# Role: taskfile-dev

Copy `task`-related files and config like a `taskfile.yml`.

The role is intended to be used on all machines (RasPi and workstation).

## Expected Variables

| Variable             | Description                                                          |
|----------------------|----------------------------------------------------------------------|
| `{{ default_user }}` | The user to install and configure for (typically the logged-in user) |

## Requirements

- Minimum Ansible version: `2.16` (`min_ansible_version` in `meta/main.yml`)
