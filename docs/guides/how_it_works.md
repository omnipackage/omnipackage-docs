---
description: "Conceptual walkthrough of `omnipackage release`: how the CLI drives rpmbuild, debuild, createrepo_c, gpg, and podman or docker internally."
---

# How it works

This page is a high-level walkthrough of what happens during `omnipackage release`. It is conceptual and explains the model, not the flags.

## What it is

OmniPackage is a thin wrapper over existing Linux packaging infrastructure. OmniPackage does not reinvent these tools:

- Build tools: `rpmbuild`, `debuild`, `makepkg`
- Repository metadata tools: `createrepo_c`, `dpkg-scanpackages`, `repo-add`
- `gpg`
- Container runtimes: `podman`, `docker`
- Package managers: `apt`, `dnf`, `zypper`, `pacman`

OmniPackage drives these tools in the correct order for each distro, with sensible defaults. As a result, one project repository can ship signed packages to many distros from one configuration file.

The [About](https://omnipackage.org/about) page gives the motivation. Native Linux packaging works well for distro maintainers. But it is a steep climb for individual developers who want their users to `apt install` their software. OmniPackage closes that gap on both sides. Developers get one configuration and one command. Users get a generated install page with four copy-paste commands.

## Two flows, one pipeline

There's a developer-side flow and a user-side flow. The pipeline produces both.

```mermaid
flowchart TD
  src["source repo"] -->|init| cfg["omnipackage config"]
  cfg -->|release| build["per-distro container build"]
  build -->|sign| pkg["signed package"]
  pkg -->|publish| repo["signed repo on S3"]
  repo --> page["generated install page"]
  page --> install["users install"]
```

### Developer side

1. **Scaffold** *(optional)*: `omnipackage init` detects the project type from marker files (for example `Cargo.toml`, `go.mod`, `CMakeLists.txt`, `pyproject.toml`). It renders a starter `.omnipackage/config.yml` and per-format template files (RPM `.spec.liquid`, `debian/` directory, pacman `PKGBUILD.liquid`). The generated templates are initial versions, not finished configurations. Edit `config.yml`, the spec, and the `debian/` files to match what your project builds and ships. If you prefer to hand-write the configuration from one of the [examples](../examples.md), skip this step.

2. **Release**: `omnipackage release` reads the configuration and does these steps for each configured distro:
    - Pulls the distro container image, for example `opensuse/leap:16.0`, `fedora:42`, `debian:trixie`, or `archlinux:latest`.
    - Runs the distro's own setup commands inside the container, for example `zypper install ...`, `apt-get install build-essential debhelper ...`, `dnf install rpmdevtools ...`, or `pacman -Syu base-devel ...`. These are not OmniPackage code. They are verbatim distro-native shell commands.
    - Renders the `.spec` (RPM), `debian/` (DEB), or `PKGBUILD` (pacman) templates with project and distro variables through Liquid. Then it invokes the distro's native build tool (`rpmbuild`, `debuild`, `makepkg`).
    - Signs the `.rpm`, `.deb`, or `.pkg.tar.zst` package with the configured GPG key. The same key signs the packages and the repository metadata.
    - Builds the repository metadata with the distro-native tool: `createrepo_c` for RPM, `dpkg-scanpackages` for DEB, and `repo-add` for pacman.
    - Uploads the signed packages and metadata to S3 or to any S3-compatible store, for example R2, GCS, B2, or MinIO. See [`s3_repository`](s3_repository.md).
    - Generates the [install page](install_page.md) (`install.html`). Next to it, it writes `install.sh`, a one-line installer that auto-detects the user's distro. It also writes `install.json`, the same per-distro data in machine-readable form for automation.

`omnipackage prime` is separate from this flow. It pre-runs the distro setup commands and snapshots the container image to a registry. Later releases then skip the slow `apt-get install build-essential` phase. See [`image_caches`](../configuration/image_caches.md).

`omnipackage` runs anywhere a container runtime does (laptop, VPS, any CI). A common setup is free end-to-end. GitHub Actions is free for public repositories. Cloudflare R2, Backblaze B2, and Google Cloud Storage have free tiers that cover small-to-mid projects.

### User side

What ends up at `<bucket_public_url>/<path_in_bucket>/install.html` is what a real end user sees:

- For DEB-family distros, the page shows four commands. The first two add the apt source and import the GPG key. The last two run `apt-get update` and `apt-get install <package>`.
- For RPM-family distros, the page shows the equivalent `dnf` or `zypper` commands.
- For pacman distros (Arch, Manjaro), the page shows three steps: import the key with `pacman-key`, add the repository `Server` to `/etc/pacman.conf`, and run `pacman -Sy <package>`.

Users who do not want to pick their distro by hand can run the one-line installer instead. It detects the distro from `/etc/os-release`, checks the CPU architecture, and runs the steps that apply:

```
curl -fsSL <bucket_public_url>/<path_in_bucket>/install.sh | sh
```

To skip the confirmation prompt, add `-y`. To override detection, add `--distro <id>`. `install.json`, next to it, exposes the same per-distro data as a machine-readable array for automation. The data includes download URLs, the GPG public key, and install commands.

After install, users receive updates through their distro's normal update command, for example `apt upgrade`, `dnf upgrade`, `zypper update`, or `pacman -Syu`. There is no opt-in updater, no Electron tray icon, and no separate channel. The repository is a normal signed repository served over HTTPS.

## What it does not do

- Build other package formats. OmniPackage builds only RPM, DEB, and pacman packages. Other formats, for example Flatpak, Snap, AppImage, and Nix, use a different approach. See [About](https://omnipackage.org/about) for the reasons. OmniPackage builds pacman packages into its own signed repository. It does not publish to the AUR.
- Host your repository. You bring the bucket. In exchange, there is no vendor lock-in, and your packages live in storage that you control.
- Sandbox installed software. Packages run with the same privileges as any package from `apt install`. There is no Flatpak-style isolation unless you ship it in your package. For example, ship an AppArmor or SELinux profile, or a `bwrap` or `firejail` wrapper around your binary.
