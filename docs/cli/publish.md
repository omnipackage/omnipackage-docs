---
description: "`omnipackage publish` reference: upload already-built RPM, DEB, and pacman packages to a configured repository."
---

# `omnipackage publish`

Upload already-built packages to a [repository](../configuration/repositories.md). Run [`omnipackage build`](build.md) first **with the same `--build-dir`**: `publish` reads the built `.rpm`, `.deb`, and `.pkg.tar.zst` artifacts from there. To build and publish in one pass with no build dir to track, use [`omnipackage release`](release.md).

```
omnipackage publish [project-dir] [flags]
```

`project-dir` defaults to `.`.

## Flags

| Flag | Default | Description |
|------|---------|-------------|
| `<project-dir>` | `.` | Project root |
| `--config-path <rel>` | `.omnipackage/config.yml` | Configuration path relative to the project root |
| `--env-file <path>` | `.env` | Env file for `${...}` substitution in `config.yml` |
| `--distros <ids...>` | **all distros in `builds:`** | Space-separated subset of distros to publish |
| `--build-dir <path>` | `$TMPDIR/omnipackage-build` | Must match the `--build-dir` of the prior `build` |
| `--fail-fast` | off | Stop when the first distro fails |
| `--image-cache <name>` | none | Image cache for the containers that generate repository metadata (`createrepo_c`, `dpkg-scanpackages`, `repo-add`) |
| `--repository <name>` | first entry in `repositories:` | Which `repositories:` entry to publish to |
| `--custom-install-page <path>` | built-in template | Override the generated `install.html` template. See [Custom install page](../guides/install_page.md#custom-install-page) |
| `--container-output <stderr|stdout|null>` | `stderr` | Where OmniPackage **prints** output from the process that runs inside the container **to the terminal**. `null` means OmniPackage prints nothing. OmniPackage's own logs always go to stdout. OmniPackage **always** writes the full container log to disk under `--build-dir`, regardless |
| `--disable-container-echo` | off | Disable `set -x` inside the container (less noisy output) |
| `--fail-log-lines <n>` | `50` | On failure with `--container-output=null`, print the last N lines of the on-disk log. OmniPackage ignores it otherwise |

## What `publish` does

For each distro:

1. Prunes previously published packages per the repository's [`retain_packages`](../configuration/repositories.md#package-retention) setting before the upload.
2. Starts a container with the distro-native repository metadata tool (`createrepo_c` for RPM, `dpkg-scanpackages` for DEB, `repo-add` for pacman).
3. Adds the built artifact to the repository tree and signs the metadata with the GPG key from `repositories.gpg_private_key_base64`.
4. Uploads the updated tree to the configured backend (S3-compatible or local filesystem).
5. Renders the [install page files](../guides/install_page.md) (`install.html`, `install.sh`, `install.json`, `badge.svg`) and writes them at the repository root.
