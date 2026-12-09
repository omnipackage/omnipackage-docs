# `omnipackage portal`

Open an interactive `bash` shell inside the base container image for a given distro. Use it to debug builds that fail. Run the same `dnf install ...`, `apt-get install ...`, or `pacman -Syu ...` lines that `setup` runs. Inspect the error. Find the correct package name. Then update `config.yml`.

```text
omnipackage portal <distro> [flags]
```

`<distro>` is the distro ID, for example `fedora_42`, `debian_13`, or `arch`. See [Supported distros](https://docs.omnipackage.org/distros/index.md) for the full list.

## Flags

| Flag                 | Default                     | Description                                                                                                                           |
| -------------------- | --------------------------- | ------------------------------------------------------------------------------------------------------------------------------------- |
| `<distro>`           | — (required)                | Distro ID                                                                                                                             |
| `--build-dir <path>` | `$TMPDIR/omnipackage-build` | OmniPackage bind-mounts it into the container at `/<basename-of-build-dir>`, so you can move files between the host and the container |

## What you get

- The plain distro base image (for example `fedora:42`, `debian:trixie`, `archlinux:latest`), **not** the post-`setup` snapshot. Use `portal` to diagnose setup, not to skip it.
- An interactive `bash` shell as root.
- `--build-dir` mounted at `/<basename>` (so `/tmp/omnipackage-build` becomes `/omnipackage-build` inside).
- `--rm` semantics: the container is discarded on `exit`. No state persists between portal sessions.

To find the correct package name for a `build_dependencies` entry:

```sh
omnipackage portal fedora_42
# inside container:
dnf install -y my-suspect-package
# or
dnf search my-keyword
```
