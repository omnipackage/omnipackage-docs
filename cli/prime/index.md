# `omnipackage prime`

`prime` pre-populates the container [image cache](https://docs.omnipackage.org/configuration/image_caches/index.md). It runs the `setup` stage of each distro and snapshots the result. Subsequent `build` and `release` runs start from the cached image and skip `setup`. `setup` is the slow `apt-get install build-essential ...` or `dnf install rpmdevtools ...` step.

```text
omnipackage prime [project-dir] [flags]
```

`project-dir` defaults to `.`. `prime` requires `image_caches:` in the configuration. Without it, `prime` errors out with `image_caches is missing`.

## Flags

| Flag                          | Default                        | Description                                                                                                            |
| ----------------------------- | ------------------------------ | ---------------------------------------------------------------------------------------------------------------------- |
| `<project-dir>`               | `.`                            | Project root                                                                                                           |
| `--config-path <rel>`         | `.omnipackage/config.yml`      | Configuration path relative to the project root                                                                        |
| `--env-file <path>`           | `.env`                         | Env file for `${...}` substitution in `config.yml`                                                                     |
| `--distros <ids...>`          | **all distros in `builds:`**   | Space-separated subset to prime                                                                                        |
| `--build-dir <path>`          | `$TMPDIR/omnipackage-build`    | Where the per-distro temporary directories live                                                                        |
| `--fail-fast`                 | off                            | Stop when the first distro fails                                                                                       |
| `--image-cache <name>`        | first entry in `image_caches:` | Which image cache to populate                                                                                          |
| \`--container-output \<stderr | stdout                         | null>\`                                                                                                                |
| `--disable-container-echo`    | off                            | Disable `set -x` inside the container (less noisy output)                                                              |
| `--fail-log-lines <n>`        | `50`                           | On failure with `--container-output=null`, print the last N lines of the on-disk log. OmniPackage ignores it otherwise |

## What `prime` does, per distro

1. Pulls the distro base image.
1. Runs the distro's `setup` and `setup_repo` commands inside a container, including any `before_build_script` from the build entry.
1. Commits that container as an image tagged `<distro_id>:<image_tag>`.
1. For `provider: registry`, logs in and pushes the image. For `provider: local`, leaves it in the container runtime's local store only.

## When to re-prime

When any input to `setup` changes, the cached image no longer reflects it. Re-prime in these cases:

- The distro's published base image receives security updates. This is the typical reason for the monthly cron in the [CI/CD guide](https://docs.omnipackage.org/guides/cicd/#prime-the-image-cache).
- `build_dependencies` change in `config.yml`.
- A `before_build_script` changes.
- The toolchain installed by `setup` changes (for example, a newer Rust from `install_rust.sh`).

The first usually runs through the scheduled cron. The rest are triggered manually through `workflow_dispatch` after the relevant change lands.
