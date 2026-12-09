# `omnipackage release`

Build and publish in one pass per distro. This is the most common command. Most users only run `release`, not the separate `build` and `publish` pair.

```text
omnipackage release [project-dir] [flags]
```

`project-dir` defaults to `.`.

`release` is not literally `build` followed by `publish`. For each distro, it builds the packages, generates the repository metadata, and signs the packages and the metadata in a single container. Then it uploads the result and renders the install page. This is why `release` does not depend on a prior `--build-dir`, while `publish` does.

Before the upload, OmniPackage prunes previously published packages per the repository's [`retain_packages`](https://docs.omnipackage.org/configuration/repositories/#package-retention) setting.

## Flags

The union of `build` and `publish` flags. Every flag has a default. The table shows the value that OmniPackage uses if the flag is omitted.

| Flag                           | Default                              | Description                                                                                                                                      |
| ------------------------------ | ------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------ |
| `<project-dir>`                | `.`                                  | Project root                                                                                                                                     |
| `--config-path <rel>`          | `.omnipackage/config.yml`            | Configuration path relative to the project root                                                                                                  |
| `--env-file <path>`            | `.env`                               | Env file for `${...}` substitution in `config.yml`                                                                                               |
| `--distros <ids...>`           | **all distros in `builds:`**         | Space-separated subset of distros                                                                                                                |
| `--build-dir <path>`           | `$TMPDIR/omnipackage-build`          | Where per-distro build subdirs live                                                                                                              |
| `--fail-fast`                  | off                                  | Stop when the first distro fails                                                                                                                 |
| `--image-cache <name>`         | none                                 | Use a configured [image cache](https://docs.omnipackage.org/configuration/image_caches/index.md)                                                 |
| `--repository <name>`          | first entry in `repositories:`       | Which `repositories:` entry to publish to                                                                                                        |
| `--version-extractor <name>`   | first entry in `version_extractors:` | Pick a [version extractor](https://docs.omnipackage.org/configuration/version_extractors/index.md) by name                                       |
| `--custom-install-page <path>` | built-in template                    | Override the generated `install.html` template. See [Custom install page](https://docs.omnipackage.org/guides/install_page/#custom-install-page) |
| \`--container-output \<stderr  | stdout                               | null>\`                                                                                                                                          |
| `--disable-container-echo`     | off                                  | Disable `set -x` inside the container (less noisy output)                                                                                        |
| `--fail-log-lines <n>`         | `50`                                 | On failure with `--container-output=null`, print the last N lines of the on-disk log. OmniPackage ignores it otherwise                           |

## `release` or separate `build` and `publish`

- **`release`**: the default. Everything happens in one container per distro, so it is also faster than the two-step pair.
- **`build` then `publish`**: use this pair to inspect the artifact before you push it to the repository. For example, install it locally or run a smoke test. Also use it to publish the same artifact to more than one repository with no rebuild.
