---
description: "`omnipackage info` reference: query project metadata without a build. Its JSON output powers CI matrices."
---

# `omnipackage info`

Query project metadata without a build. This is useful in CI scripts. The JSON form of `--list-distros` drives the GitHub Actions matrix in the [CI/CD guide](../guides/cicd.md).

```
omnipackage info [project-dir] [flags]
```

`project-dir` defaults to `.`. You must set `--list-distros` or `--show-install-page-url`. Otherwise, the command prints nothing.

## Flags

| Flag | Default | Description |
|------|---------|-------------|
| `<project-dir>` | `.` | Project root |
| `--config-path <rel>` | `.omnipackage/config.yml` | Configuration path relative to the project root |
| `--env-file <path>` | `.env` | Env file for `${...}` substitution in `config.yml` |
| `--list-distros` | off | Print every `distro:` ID from `builds:` |
| `--show-install-page-url` | off | Print the URL where OmniPackage will publish the install page |
| `--repository <name>` | first entry in `repositories:` | Repository that `--show-install-page-url` uses |
| `--format <plain|json>` | `plain` | Output format. JSON is only meaningful with `--list-distros` |

## Examples

```sh
# Plain list of distros, one per line
omnipackage info . --list-distros

# JSON array — for CI matrix generation
omnipackage info . --list-distros --format json

# Where the install page will land for the default repository
omnipackage info . --show-install-page-url

# ...for a specific repository
omnipackage info . --show-install-page-url --repository "Linux packages - stable"
```
