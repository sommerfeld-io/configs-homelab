# Role: taskfile-dev

Copy `task`-related files and config like a `taskfile.yml`.

The role is intended to be used on all machines (RasPi and workstation).

Every machine gets its own `~/taskfile.yml`, which includes the shared taskfiles from `~/.taskfiles`. The shared taskfiles live in `files/includes`, one per task prefix (e.g. `taskfile-git.yml` for `git:`), and the role copies the whole folder. Add shared tasks there instead of repeating them in each taskfile, and list new files under `includes` in every taskfile that should have them.

## Default Variables

| Variable                    | Default                               | Description                                                                                                        |
|-----------------------------|---------------------------------------|--------------------------------------------------------------------------------------------------------------------|
| `taskfile_dev_includes_dir` | `/home/{{ default_user }}/.taskfiles` | Folder the shared taskfiles are copied to. The taskfiles include them from `./.taskfiles`, so change both together |

## Expected Variables

| Variable             | Description                                                          |
|----------------------|----------------------------------------------------------------------|
| `{{ default_user }}` | The user to install and configure for (typically the logged-in user) |

## Requirements

- Minimum Ansible version: `2.16` (`min_ansible_version` in `meta/main.yml`)
