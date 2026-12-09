---
description: "Overview of the `omnipackage` CLI: build, publish, release, info, gpg, portal, prime subcommands."
---

# CLI reference

OmniPackage ships a single binary, `omnipackage`, with several subcommands.

## Commands

| Command | Purpose |
|---------|---------|
| [`init`](init.md) | Scaffold `.omnipackage/` for a new project |
| [`build`](build.md) | Build packages inside containers, with no publish step |
| [`publish`](publish.md) | Upload already-built packages to a repository |
| [`release`](release.md) | `build` and `publish` in one pass per distro |
| [`prime`](prime.md) | Pre-populate the image cache |
| [`info`](info.md) | Query project metadata (distros, install-page URL) |
| [`gpg`](gpg.md) | Generate and convert GPG keys |
| [`portal`](portal.md) | Open an interactive shell in a distro's build container |

## Global options

| Flag | Description |
|------|-------------|
| `--container-runtime <docker|podman>` | Override container runtime autodetection. You can also set it with `OMNIPACKAGE_CONTAINER_RUNTIME` |

If neither is set, OmniPackage uses `podman` when it is available, otherwise `docker`. The command fails if neither is in `$PATH`.

## Environment variables

| Variable | Effect |
|----------|--------|
| `OMNIPACKAGE_CONTAINER_RUNTIME` | Same as `--container-runtime`. If both are set, the flag takes precedence |
| `OMNIPACKAGE_BUILD_DIR` | Same as `--build-dir`. If both are set, the flag takes precedence. OmniPackage treats an empty string as unset and uses the default |
| `NO_COLOR` | Disable ANSI colors in OmniPackage's own log output |

## Common per-command flags

The project flags (`<project-dir>`, `--config-path`, `--env-file`) apply to `build`, `publish`, `release`, `prime`, and `info`. The job flags (the rest of the table) apply to all of them except `info`. Every flag has a default. Most invocations only need `<project-dir>`, which itself defaults to the current directory.

| Flag | Default | Description |
|------|---------|-------------|
| `<project-dir>` | `.` (current dir) | Positional path to the project root |
| `--config-path <rel>` | `.omnipackage/config.yml` | Configuration path relative to the project root |
| `--env-file <path>` | `.env` | `.env` file for `${...}` substitution in `config.yml`. Relative paths resolve from the current directory, not `<project-dir>` |
| `--distros <ids...>` | **all distros configured in `builds:`** | Space-separated list of distro IDs to act on |
| `--build-dir <path>` | `$TMPDIR/omnipackage-build` (typically `/tmp/omnipackage-build`) | Where intermediate build artifacts go. Per-distro subdirs live under here. You can also set it with `OMNIPACKAGE_BUILD_DIR` |
| `--fail-fast` | off (continue with remaining distros on error) | Instead, stop when the first distro fails |
| `--image-cache <name>` | none (no cache, full setup runs every time) | Use a configured [image cache](../configuration/image_caches.md) by name |

`--distros`, `--image-cache`, `--repository`, and `--version-extractor` also accept their first-letter short forms (`-d`, `-i`, `-r`, `-v`) on every command that takes them.

## Common log flags

`build`, `publish`, `release`, and `prime` share these. OmniPackage's own progress logs always go to stdout. The flags below control output from the process that runs **inside** the container. OmniPackage always writes the full container log to disk under `--build-dir`, regardless of these settings.

| Flag | Default | Description |
|------|---------|-------------|
| `--container-output <stderr|stdout|null>` | `stderr` | Where OmniPackage **prints** the container's stdout and stderr **to the terminal**. `null` means no terminal output. The default keeps container output on stderr so it doesn't mix with OmniPackage's own stdout logs |
| `--disable-container-echo` | off (`set -x` enabled inside the container) | Quieter container output |
| `--fail-log-lines <n>` | `50` | On failure with `--container-output=null`, print the last N lines of the on-disk log. OmniPackage ignores it otherwise, because the output already went to the terminal live |
