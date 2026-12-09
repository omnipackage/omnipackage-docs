# `builds`

Each entry in `builds:` is one build target: one package build for one distro. A project that ships to Debian 12 and Fedora 40 has two `builds` entries. Typically, YAML anchors deduplicate them so that shared fields live in one place.

## Keys per build entry

| Key                        | Required    | Description                                                                                                                                                                                                                                                |
| -------------------------- | ----------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `distro`                   | yes         | Distro ID. See [Supported distros](https://docs.omnipackage.org/distros/index.md). OmniPackage skips unknown IDs at build time without a message                                                                                                           |
| `package_name`             | yes         | Name of the `.rpm`, `.deb`, or `.pkg.tar.zst` package that the build produces                                                                                                                                                                              |
| `maintainer`               | yes         | `Name <email>`. OmniPackage writes it to the `Maintainer:` field of the spec or control file and to the changelog entries                                                                                                                                  |
| `homepage`                 | yes         | Project URL. OmniPackage writes it to the spec `URL:` field and the DEB `Homepage:` field                                                                                                                                                                  |
| `description`              | yes         | Short package description                                                                                                                                                                                                                                  |
| `build_dependencies`       | no          | Distro package names installed in the container before the build. **Names differ per distro family** (`qt6-base-dev` on Debian, `qt6-qtbase-devel` on Fedora). This is the primary reason for per-family anchors                                           |
| `runtime_dependencies`     | no          | Distro package names declared as runtime dependencies. Most projects need few or none. See below                                                                                                                                                           |
| `before_build_script`      | no          | Path (relative to the source directory) to a shell script that runs inside the container before the package build. For example, use it to install a toolchain that isn't in the distro repositories                                                        |
| `rpm.spec_template`        | RPM only    | Path (relative to the source directory) to a `.spec.liquid` file. Required for RPM-format distros                                                                                                                                                          |
| `deb.debian_templates`     | DEB only    | Path (relative to the source directory) to a directory of `debian/*.liquid` files. Required for DEB-format distros                                                                                                                                         |
| `pacman.pkgbuild_template` | pacman only | Path (relative to the source directory) to a `PKGBUILD.liquid` file. Required for pacman-format distros (Arch, Manjaro)                                                                                                                                    |
| *(custom fields)*          | no          | Arbitrary scalar values (string, bool, int, float) that OmniPackage passes straight into the template context. OmniPackage does not support arrays or objects. See [Templates](https://docs.omnipackage.org/guides/templates/#custom-per-distro-variables) |

OmniPackage reads only the `rpm:`, `deb:`, or `pacman:` block that matches the distro's package format, so each build entry needs the block for its format. Usually, you define them once with a YAML anchor (see below) and do not repeat them.

OmniPackage ignores unknown top-level keys in `config.yml` without a message. This lets the anchor pattern below work cleanly.

### When `runtime_dependencies` is needed

Rarely. During the package build, `rpmbuild` and `dpkg-shlibdeps` scan the linked libraries of the built binaries. They automatically add the distro packages that provide these libraries as dependencies, so the package already declares everything that it links against dynamically.

Explicit entries matter for:

- **`dlopen`-loaded libraries.** They are not in `DT_NEEDED`, so the build-time scanner cannot see them. List everything that the package loads by name at runtime (plugins, optional codecs, GPU backends).
- **Non-library runtime requirements.** These include external tools that the package shells out to (`gpg`, `ffmpeg`, `podman`). They also include data-only packages, fonts, and themes.
- **Choice between alternatives.** If more than one distro package can satisfy the same need (for example, `podman` or `docker`), declare the alternation explicitly. See the syntax below.

### `runtime_dependencies` syntax

Each entry is a plain distro package name like `gpg` or `libqt5multimedia5-plugins`. This is sufficient for most projects. Strings pass through verbatim into the rendered spec or control file, so use the syntax that the target distro's package format understands.

If more than one distro package can satisfy the same need, use an OR-alternative form. DEB uses pipe-OR (`pkg | other-pkg`). RPM uses rich-dependency syntax (`(pkg or other-pkg)`). If a single distro package provides what you want, write its name as a plain string.

```yaml
# Typical case: plain package names
runtime_dependencies: [gpg, ffmpeg]

# Alternation: only when either provider is acceptable
runtime_dependencies: ["podman | docker", gpg]              # DEB target
runtime_dependencies: ["(podman or docker)", gpg]           # RPM target
```

## Remove duplication with YAML anchors

Without anchors, a project that ships to ten distros repeats `package_name`, `maintainer`, `homepage`, `description`, and the template paths ten times. With anchors, each build entry shrinks to one or two lines.

A typical layout has three layers: **common** (shared across every build), **per-format** (RPM or DEB, plus template paths), and **per-distro-family** (where dependency lists diverge):

```yaml
common: &common
  package_name: my-app
  maintainer: "You <you@example.com>"
  homepage: https://example.com
  description: A short description

rpm: &rpm
  <<: *common
  rpm:
    spec_template: ".omnipackage/my-app.spec.liquid"

deb: &deb
  <<: *common
  deb:
    debian_templates: ".omnipackage/deb"

pacman: &pacman
  <<: *common
  build_dependencies: [gcc, make, cmake]
  pacman:
    pkgbuild_template: ".omnipackage/PKGBUILD.liquid"

debian_family: &debian_family
  build_dependencies: [build-essential, cmake]
  <<: *deb

fedora_family: &fedora_family
  build_dependencies: [gcc, make, cmake]
  <<: *rpm

builds:
  - distro: "debian_12"
    <<: *debian_family
  - distro: "debian_13"
    <<: *debian_family
  - distro: "ubuntu_24.04"
    <<: *debian_family
  - distro: "fedora_42"
    <<: *fedora_family
  - distro: "almalinux_9"
    <<: *fedora_family
  - distro: "arch"
    <<: *pacman
  - distro: "manjaro"
    <<: *pacman
```

Syntax notes:

- `&name` defines an anchor. `*name` references it.
- `<<:` is YAML's merge key. It copies every key from the referenced mapping into the current one. Keys defined explicitly on the entry override merged values.
- Anchors chain transitively: `*debian_family` merges `*deb`, which merges `*common`, so each `builds` entry inherits everything up the chain.
- The top-level keys `common:`, `rpm:`, `deb:`, `pacman:`, `debian_family:`, and `fedora_family:` are YAML scratch space for anchors. They are not OmniPackage configuration. The parser reads only `version_extractors:`, `builds:`, `repositories:`, `image_caches:`, `secrets:`, and `ignore_source_files:`.
- Arch and Manjaro share one `*pacman` anchor. They use the same package format and the same package names, and both are rolling releases, so they do not need a per-distro split.
- Per-distro entries can still override any key. For example, one distro can have a different `build_dependencies` list, and older distros can have a `before_build_script`. Explicit keys win over merged ones.

For a multi-format project at scale (Qt5 and Qt6 splits, per-distro CMake flags), see [`mpz/.omnipackage/config.yml`](https://github.com/olegantonyan/mpz/blob/master/.omnipackage/config.yml). For `before_build_script` on older distros only, see [`omnipackage-rs/.omnipackage/config.yml`](https://github.com/omnipackage/omnipackage-rs/blob/master/.omnipackage/config.yml).

## Custom fields

Any field on a build entry beyond the keys above lands in the [template context](https://docs.omnipackage.org/guides/templates/#custom-per-distro-variables) under the same name. Use it for per-distro variation that doesn't fit `build_dependencies` or `runtime_dependencies`: CMake flags, environment exports, feature toggles. Values must be scalars (strings, bools, ints, floats). OmniPackage does not support arrays or nested objects.

```yaml
- distro: "ubuntu_20.04"
  build_dependencies: [curl, make, gcc-10]
  ENV_EXPORTS: "export CC=gcc-10"
  before_build_script: ".omnipackage/install_rust.sh"
  <<: *deb
```

`{{ ENV_EXPORTS }}` expands inside the spec or `debian/rules` template to set up the correct toolchain before the build. Distros that don't set `ENV_EXPORTS` get an empty string, so the same template works everywhere without `{% if %}` guards.
