# `omnipackage publish`

Upload already-built packages to a [repository](https://docs.omnipackage.org/configuration/repositories/index.md). Run [`omnipackage build`](https://docs.omnipackage.org/cli/build/index.md) first **with the same `--build-dir`**: `publish` reads the built `.rpm`, `.deb`, and `.pkg.tar.zst` artifacts from there. To build and publish in one pass with no build dir to track, use [`omnipackage release`](https://docs.omnipackage.org/cli/release/index.md).

```text
omnipackage publish [project-dir] [flags]
```

`project-dir` defaults to `.`.

## Flags

| Flag                           | Default                        | Description                                                                                                                                      |
| ------------------------------ | ------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------ |
| `<project-dir>`                | `.`                            | Project root                                                                                                                                     |
| `--config-path <rel>`          | `.omnipackage/config.yml`      | Configuration path relative to the project root                                                                                                  |
| `--env-file <path>`            | `.env`                         | Env file for `${...}` substitution in `config.yml`                                                                                               |
| `--distros <ids...>`           | **all distros in `builds:`**   | Space-separated subset of distros to publish                                                                                                     |
| `--build-dir <path>`           | `$TMPDIR/omnipackage-build`    | Must match the `--build-dir` of the prior `build`                                                                                                |
| `--fail-fast`                  | off                            | Stop when the first distro fails                                                                                                                 |
| `--image-cache <name>`         | none                           | Image cache for the containers that generate repository metadata (`createrepo_c`, `dpkg-scanpackages`, `repo-add`)                               |
| `--repository <name>`          | first entry in `repositories:` | Which `repositories:` entry to publish to                                                                                                        |
| `--custom-install-page <path>` | built-in template              | Override the generated `install.html` template. See [Custom install page](https://docs.omnipackage.org/guides/install_page/#custom-install-page) |
| \`--container-output \<stderr  | stdout                         | null>\`                                                                                                                                          |
| `--disable-container-echo`     | off                            | Disable `set -x` inside the container (less noisy output)                                                                                        |
| `--fail-log-lines <n>`         | `50`                           | On failure with `--container-output=null`, print the last N lines of the on-disk log. OmniPackage ignores it otherwise                           |

## What `publish` does

For each distro:

1. Prunes previously published packages per the repository's [`retain_packages`](https://docs.omnipackage.org/configuration/repositories/#package-retention) setting before the upload.
1. Starts a container with the distro-native repository metadata tool (`createrepo_c` for RPM, `dpkg-scanpackages` for DEB, `repo-add` for pacman).
1. Adds the built artifact to the repository tree and signs the metadata with the GPG key from `repositories.gpg_private_key_base64`.
1. Uploads the updated tree to the configured backend (S3-compatible or local filesystem).
1. Renders the [install page files](https://docs.omnipackage.org/guides/install_page/index.md) (`install.html`, `install.sh`, `install.json`, `badge.svg`) and writes them at the repository root.
