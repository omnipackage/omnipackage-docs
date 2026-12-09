---
description: "Real-world OmniPackage projects and minimal per-language templates: C, C++, CMake, Rust, Go, Python, Ruby, Crystal, Electron, Tauri."
---

# Examples

Minimal single-purpose projects live in the [examples repository]({{ examples_github_url }}), one for each combination of language and build system: `c_makefile`, `crystal`, `electron`, `go`, `python`, `ruby`, `rust`, `tauri`, `c_with_secrets`. Each ships a ready-to-use `.omnipackage/config.yml` (RPM, DEB, and pacman targets) and a README.

## Real-world projects

These larger configurations use more of OmniPackage: many distros, per-distro overrides, GitHub Actions, package signatures, and S3.

### mpz

[`olegantonyan/mpz`](https://github.com/olegantonyan/mpz) is a Qt desktop music player (C++ and CMake). The [`.omnipackage/config.yml`](https://github.com/olegantonyan/mpz/blob/master/.omnipackage/config.yml) demonstrates:

- **36 build targets** across openSUSE, Debian, Ubuntu, Fedora, AlmaLinux, RockyLinux, Mageia, Arch, and Manjaro.
- **Per-distro Qt version split** with YAML anchors (`*debian_qt5` and `*debian_qt6`, `*readhat_qt5` and `*readhat_qt6`). Each anchor sets the correct `build_dependencies`. For Qt5, it also passes `CMAKE_EXTRA_CLI: "-DUSE_QT5=ON"`.
- **`runtime_dependencies`** for Qt5 multimedia plugins on Debian-family distros.
- **Two `version_extractors`**: a shell extractor that produces `2.99~next.<timestamp>.<sha>` for the rolling channel, and a `file` extractor that pulls the stable version from `CMakeLists.txt` with a regex.
- **Custom RPM spec** (`mpz.spec.liquid`), **DEB templates directory** (`.omnipackage/deb`), and **pacman `PKGBUILD`** (`.omnipackage/PKGBUILD.liquid`). Arch and Manjaro build against Qt6 through a shared `*pacman` anchor.
- **Cloudflare R2** with `cloudflare_zone_id` and `cloudflare_api_token` for cache purges after each publish.
- Related **GitHub Actions workflows** in [`.github/workflows`](https://github.com/olegantonyan/mpz/tree/master/.github/workflows). The [CI/CD guide](guides/cicd.md) explains this reference setup step by step.

### omnipackage-rs

[`omnipackage/omnipackage-rs`](https://github.com/omnipackage/omnipackage-rs) is OmniPackage, built with itself. The [`.omnipackage/config.yml`](https://github.com/omnipackage/omnipackage-rs/blob/master/.omnipackage/config.yml) addresses a different problem: how to ship a Rust binary on distros whose packaged toolchain is too old.

- **`before_build_script: .omnipackage/install_rust.sh`** on older distros (Debian 11 and 12, Ubuntu 20.04, openSUSE Leap, AlmaLinux, RockyLinux) installs a current toolchain with rustup before the build. Newer distros (Fedora 41+, openSUSE Tumbleweed, Arch, Manjaro) skip the script and use distro-packaged `rust` and `cargo`.
- **Cross-format `runtime_dependencies`**: DEB pipe-OR `["podman | docker", "gpg"]` and RPM rich deps `["(podman or docker)", "gpg"]`. pacman `depends` can't express alternatives, so it hard-depends `["gnupg", "podman"]`. Docker goes in `optdepends`. The intent is the same, but the syntax is different.
- **Per-distro `ENV_EXPORTS`**: Ubuntu 20.04 needs `export CC=gcc-10` because the default compiler is too old for some dependencies.
- **Two `image_caches`** that point at the same GHCR registry under different namespaces (org and personal). They are for builds from forks or contributor accounts.
- **`cargotoml` version extractor** reads the version directly from `Cargo.toml`.
- Related **GitHub Actions workflows** in [`.github/workflows`](https://github.com/omnipackage/omnipackage-rs/tree/master/.github/workflows). The shape mirrors mpz, plus a `bootstrap-binary` job that builds the binary from source, since OmniPackage builds itself.

Either project is a reasonable base. For many-distro setups with YAML anchors, copy mpz. To bootstrap a toolchain inside the build container, copy omnipackage-rs.
