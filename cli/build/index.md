# `omnipackage build`

`build` builds packages for the distros defined in `.omnipackage/config.yml`. It does not publish them. A successful run produces `.rpm`, `.deb`, or `.pkg.tar.zst` files under `--build-dir`, ready for [`publish`](https://docs.omnipackage.org/cli/publish/index.md).

```text
omnipackage build [project-dir] [flags]
```

`project-dir` defaults to `.`, so plain `omnipackage build` works from the project root.

## Flags

Every flag has a default. The table shows the value that OmniPackage uses if the flag is omitted.

| Flag                          | Default                              | Description                                                                                                                                                                             |
| ----------------------------- | ------------------------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `<project-dir>`               | `.`                                  | Project root                                                                                                                                                                            |
| `--config-path <rel>`         | `.omnipackage/config.yml`            | Configuration path relative to the project root                                                                                                                                         |
| `--env-file <path>`           | `.env`                               | Env file for `${...}` substitution in `config.yml`                                                                                                                                      |
| `--distros <ids...>`          | **all distros in `builds:`**         | Space-separated subset of distro IDs                                                                                                                                                    |
| `--build-dir <path>`          | `$TMPDIR/omnipackage-build`          | Where per-distro build subdirs live                                                                                                                                                     |
| `--fail-fast`                 | off                                  | Stop when the first distro fails                                                                                                                                                        |
| `--image-cache <name>`        | none                                 | Use a configured [image cache](https://docs.omnipackage.org/configuration/image_caches/index.md). Prime the cache first with [`prime`](https://docs.omnipackage.org/cli/prime/index.md) |
| `--version-extractor <name>`  | first entry in `version_extractors:` | Pick a [version extractor](https://docs.omnipackage.org/configuration/version_extractors/index.md) by name                                                                              |
| \`--container-output \<stderr | stdout                               | null>\`                                                                                                                                                                                 |
| `--disable-container-echo`    | off                                  | Disable `set -x` inside the container (less noisy output)                                                                                                                               |
| `--fail-log-lines <n>`        | `50`                                 | On failure with `--container-output=null`, print the last N lines of the on-disk log. OmniPackage ignores it otherwise, because output already went to the terminal live                |

## Notes

- The build matrix is `--distros` intersected with `builds:`. If `--distros` is omitted, the matrix uses all configured distros. Each entry runs in its own container. One distro's failure does not affect the others unless `--fail-fast` is set.
- Pass the same `--build-dir` to a follow-up [`publish`](https://docs.omnipackage.org/cli/publish/index.md). `publish` reads the built artifacts from there.
