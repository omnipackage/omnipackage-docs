---
description: "How to fix OmniPackage build failures: absent dependencies, unpackaged files, link errors, OOM, and per-distro package-name lookup."
---

# Troubleshooting

OmniPackage builds every package in a clean per-distro container. As a result, problems that never appear in a local build surface here: absent distro packages, private headers, and foreign-arch binaries. Match the message in your build log to a fix below. For the build patterns these fixes refer to, see [Build recipes](build_recipes.md).

## Dependencies and packaging

| Symptom in the build log | Cause | Fix |
|---|---|---|
| `Failed to find required Qt component "…Private"` | The project or a bundled library uses Qt private headers. The base `*-devel` package omits them. Locally, this is often only a warning. | Add the private-headers package to `build_dependencies`. See the [Qt6 map](build_recipes.md#qt6-dependencies). |
| `Installed (but unpackaged) file(s) found` (rpm) | `cmake --install` ran a bundled library's own install rules (headers, `.a`, cmake config). | Install only your own [component](build_recipes.md#cmake-and-qt): `cmake --install _build --component myapp`. |
| deb: `missing find_package for IMPORTED target`, or the fetched targets are absent | `dh_auto_configure` forces `-DFETCHCONTENT_FULLY_DISCONNECTED=ON`, which blocks CPM and FetchContent. | Drive `cmake` directly in `debian/rules`. See [CMake and Qt](build_recipes.md#cmake-and-qt). |
| `No provider of '<pkg>'` (dnf, zypper) · `Unable to locate package` (apt) | The package name is wrong for that distro family. | Look up the real name ([below](#find-the-correct-package-name)). Then fix the family anchor. |
| The app cannot load its own `libfoo.so` at runtime (Fedora, openSUSE, EL, Mageia) | The project hardcodes `install(DESTINATION lib)`. The libraries land in `/usr/lib`, not the `lib64` loader path. | Relocate `/usr/lib/*` → `%{_libdir}` in the spec. See [CMake and Qt](build_recipes.md#cmake-and-qt). |
| `dpkg-shlibdeps: no dependency information found for …/libfoo.so` | A private or unversioned internal library has no shlibs entry. | Add `override_dh_shlibdeps:` with `--ignore-missing-info`. rpm needs nothing. See [CMake and Qt](build_recipes.md#cmake-and-qt). |
| Runtime: `<Type> is not a type` · `module "QtQuick.X" is not installed` · blank UI | A dlopened QML module or the SVG plugin is not a dependency, because these are not auto-detected. Or the app uses a private module that a newer Qt no longer exposes. | List the module in `runtime_dependencies`. See the [QML map](build_recipes.md#qt6-dependencies). If it is an app bug, [patch the staged source](build_recipes.md#patch-the-staged-source). |
| Wrong or empty `version` in the package | The version_extractor regex didn't match. | The regex runs over the whole file. Use one capture group and a unique prefix like `project(`. See [version_extractors](../configuration/version_extractors.md). |
| `add_subdirectory … does not contain a CMakeLists.txt`, empty `libs/<sub>` | The Git submodules are not initialized. OmniPackage stages the working tree verbatim. | Run `git submodule update --init --recursive` before you build. `--recursive` is necessary for nested submodules. |
| `unzip: not found` (or another tool) mid-build, but local builds are fine | A bundled dependency's build step shells out to a helper present on one base image but not another. | Add the tool to `build_dependencies` for every family. |
| Local `cmake` or `make` succeeds, but the container build fails | The container lacks packages your machine has (private headers, newer Qt). | This is expected. Always validate with a real `omnipackage build`, not a local configure. |
| Build host reboots or processes are OOM-killed | Concurrent builds and/or full `make -j` or `cmake --build --parallel` exhaust RAM. Qt is heavy. | Build one distro at a time locally. Keep parallelism for CI. |
| `dpkg: command not found` when you inspect a `.deb` | The build host isn't Debian. | Read the `.deb` with `ar`+`tar`. See [Verifying a built package](build_recipes.md#verify-a-built-package). |
| `bogus date in %changelog` (rpm) | The weekday doesn't match the date. | Use a real weekday (`date -d 2026-06-01 +%a`). |
| Dependency install 404s on an end-of-life release | Archived base-image repositories no longer resolve. | Drop EOL distros from `builds:`. |
| `mageia_cauldron`: metadata 404 on all mirrors | The checksums of the rolling repository are out of sync. Your configuration is not the cause. | Retry later, or drop `mageia_cauldron`. |

## Electron and Node

| Symptom in the build log | Cause | Fix |
|---|---|---|
| openSUSE Tumbleweed: `curl`, `wget`, or `zypper` → `undefined symbol: ngtcp2_crypto_*` | When `curl` or `wget` is in `build_dependencies`, the install upgrades `libcurl-mini4` to a skewed `libcurl4`. This breaks every libcurl tool, including zypper. | Remove `curl` and `wget` from the openSUSE `build_dependencies`. The base image's curl already works for nvm. |
| rpm: `nothing provides 'libX.so()(64bit)'` (libffmpeg, libnss3, a musl `libc.so`…) | Bundled private libraries are needed by **unversioned** soname with no Provides. | Exclude them with `%global __requires_exclude ^.+\\.so\\(\\)\\(64bit\\)$`. Prune foreign prebuilts. See [Electron and Node](build_recipes.md#electron-and-node). |
| `__requires_exclude` strips real dependencies, or has no effect | The spec parser eats one backslash, so a single `\(` matches every soname. | Use **double** backslashes: `\\.so\\(\\)`. |
| `/usr/bin/strip: Unable to recognise the format … arm64.node` | rpm's strip pass hit a foreign-arch prebuilt binary that a dependency bundles. | For rpm, add `%define __os_install_post %{nil}`. For deb, add an empty `override_dh_strip:`. Prune foreign prebuilts. |
| `fatal error: source_location: No such file or directory` | A native module needs C++20 `<source_location>` (libstdc++ ≥ gcc 11). The compiler is older. | Add a versioned gcc ≥ 11. Symlink it in `before_build_script`. As an alternative, drop the distro. |
| `unrecognized command line option '-std=gnu++20'` | The default compiler is older than gcc 10. | Use the same fix as above. |

## pacman and Arch

| Symptom in the build log | Cause | Fix |
|---|---|---|
| `undefined symbol: aws_lc_*_SHA512` and other prebuilt C and asm link errors | makepkg enables LTO by default, which can't link prebuilt objects. | Add `options=('!lto')` to the PKGBUILD. |
| `bundle: command not found` in `package()` | Arch's `ruby` ships no bundler executable. | Run `gem install --user-install --no-document bundler`. Add `$(ruby -e 'puts Gem.user_dir')/bin` to `PATH`. |
| Manjaro: `lib*.so.N: cannot open shared object` when you install build dependencies | A bare `pacman -Sy <pkg>` is a partial upgrade against a base image that lags behind. | Always use `pacman -Syu`. OmniPackage's setup already does. This only bites in your own pacman commands. |

## Find the correct package name

When a build aborts at the dependency install, the package name is wrong for that family. Open a shell in the plain base image. Then search:

```sh
omnipackage portal opensuse_tumbleweed   # zypper se -s qt6 | grep -i 5compat
omnipackage portal fedora_42             # dnf provides '*/Qt6GuiPrivateConfig.cmake'
omnipackage portal debian_13             # apt-get update && apt-cache search qt6-.*private
omnipackage portal arch                  # pacman -Ss qt6   (base-devel is preinstalled)
```

!!! note
    Family names diverge in unexpected ways. openSUSE's Core5Compat package is `qt6-qt5compat-devel` (same as Fedora), **not** `qt6-core5compat-devel`.

The full per-family Qt6 list is in [Build recipes → Qt6 dependencies](build_recipes.md#qt6-dependencies).
