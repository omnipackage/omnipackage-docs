---
description: "Recommended conventions for OmniPackage-built RPM, DEB, and pacman packages: versioning, dependencies, signing, and repository layout."
---

# Best practices

This page gives conventions that make OmniPackage-built packages behave well on the distros they target. OmniPackage does not enforce them. They are guidance from production packaging.

## Add one repository, install works

This is the contract with the user: **a user adds your OmniPackage repository and nothing else, and `apt install <your-package>` or `dnf install <your-package>` resolves cleanly. The repositories that the distro ships with supply every runtime dependency.** The user does not need third-party repositories (for example PPAs or Copr) or manual `.deb` downloads for a transitive dependency.

That contract is what keeps the generated `install.html` a four-line snippet instead of a small howto. Everything else on this page is a result of this contract.

## One project per repository

Host a single project per OmniPackage repository. The generated install flow assumes it, and the user experience falls apart otherwise.

`install.html` ends in `apt install <your-package>`. It names one package, so there is no ambiguity. If you stack unrelated projects into one bucket, this breaks in one of two ways:

- **Audiences that do not overlap.** Users who add your repository see package names they do not recognize. Every `apt search` hit becomes "what is this, and why is it on my system?" The trust signal of a focused repository is gone.
- **Audiences that overlap.** Users who install more than one of your projects hit a duplicate-source warning. To prevent it, the install page for project B must detect that project A's repository is already configured and skip the add step. To do that portably for each package manager (`apt`, `dnf`, `zypper`, `pacman`), the install snippet needs extra shell logic. The snippet does not currently carry this logic.

"Add this repository, then pick from the list" may come in a future release. Until then, keep one project per repository. You can share the bucket itself. Use a distinct [`path_in_bucket`](../configuration/repositories.md) per project to isolate each repository tree. Separate buckets work too but are not required.

Some users prefer not to have many third-party repositories on their system. But the trust decision is per-source, not per-package. The system-side cost of three small focused repositories is approximately the same as the cost of one large repository.

## Runtime dependencies must come from the distro's standard repositories

Every package in `runtime_dependencies` must resolve from the distro's default repositories. This also applies to every shared library that the binary links at run time. On Debian, these are `main`. On Ubuntu, these are `main` and `universe`. On other distros (for example Fedora, openSUSE, AlmaLinux, and Rocky), these are the default repositories. Those are the repositories every install of the distro already has configured.

This is a feature, not a constraint. A dependency on `libssl` or `qt6-base` resolves instantly, picks up security updates through `apt upgrade` or `dnf upgrade`, and adds nothing to your package's disk footprint.

This has two consequences:

- **Pick library versions available across your distro matrix.** If you list `qt6` on a distro that only ships `qt5`, the package will not install. To fix this, narrow the supported distros or carry a per-distro variant with [per-distro custom variables](templates.md#custom-per-distro-variables). [`mpz`](https://github.com/olegantonyan/mpz) builds Qt5 on older distros and Qt6 on newer ones. Distro lifetimes filter further. Do not work around a version that exists only on an EOL release.
- **Do not bundle what the distro already ships.** If the distro provides `libcurl` or `zlib`, a vendored copy wastes space and pins you to the version you bundled. A CVE in that library stays unpatched until *you* cut a new release.

## When a dependency isn't available, static-link it

OmniPackage is not a distro. You publish your own repository, maintain only your own packages, and nobody downstream recompiles against your shared libraries. That changes the rules.

Distro packaging policies (for example Debian Policy, Fedora Packaging Guidelines, and openSUSE's) generally forbid bundled or statically-linked third-party libraries. They require everything to link against system shared libraries. That rule exists because the distro maintains the entire dependency graph: one `libfoo` security update flows to every consumer at once. Bundled copies break that guarantee.

You do not ship into that graph. So the rule relaxes from a requirement to a recommendation. **If the distro has the shared library, prefer it. If it does not, static-link the library.**

Static linkage is the correct choice in these cases:

- **Library missing from one distro in your matrix.** If Debian 12 does not ship a recent enough `libfmt`, statically link `libfmt` into the one Debian 12 build. This is a better trade than to drop Debian 12. Everywhere else still uses the system shared library.
- **Library too old on one distro.** The shape is the same. Your code needs `libfoo >= 11`, but Ubuntu 22.04 has `libfoo 9`. Static-link `libfoo` only on Ubuntu 22.04. Use the shared `libfoo` everywhere else. See [`mpz`](https://github.com/olegantonyan/mpz) for the same pattern applied to Qt5 and Qt6 build flags.
- **Languages that static-link by default.** Rust and Go produce static binaries against their own crates and packages as a matter of course. That is idiomatic, so do not fight it. Typically, only `libc` and a small set of system libraries remain dynamic. Those *should* stay dynamic so they pick up distro security updates.

In practice this is a narrow exception, not a blanket policy. Most of the dependency list still points at distro-shipped packages. You static-link one or two libraries on the specific distros that need it. If you static-link *most* dependencies on *most* distros, look at the setup again. Usually the distro matrix is wrong, or the library choice is.

## `before_build_script` is for build-time tools, not runtime dependencies

When a distro's compiler or toolchain is too old, use [`before_build_script`](../configuration/builds.md). This shell script runs inside the build container before the package build. Typically, it installs a newer toolchain. For example, you can pull a current Rust with `rustup`, install a recent Node with `nvm`, or drop in a newer CMake from upstream. [`omnipackage-rs`](https://github.com/omnipackage/omnipackage-rs) does this on older distros and uses distro-packaged Rust on newer ones.

The key distinction: `before_build_script` provisions the **build environment**, not the **user's machine**. OmniPackage discards everything that the script installs, together with the container, after the build. The produced `.deb`, `.rpm`, or `.pkg.tar.zst` must still satisfy the rule above: every runtime dependency must come from the distro's standard repositories.

So: use `before_build_script` freely for a modern toolchain. Do not use it to paper over a runtime dependency you cannot satisfy. The result is a package that builds and installs but fails to launch, because the build-time `libfoo` is not on the user's machine. If a runtime library is not in the distro's standard repositories, static-link it (above) instead.

## Test the installed package, not just the build

A successful `omnipackage release` means the package built and the repository signed cleanly. It does not mean the package *installs and runs* on a fresh system. Build hosts have headers, build tools, and prior dependency installations that production user machines do not. Some packages depend on a `-devel` or `-dev` package by mistake, or link a `before_build_script`-installed library. Such a package builds fine. For the first user who tries it, it fails on `apt install` or at first launch.

[`omnipackage portal`](../cli/portal.md) provides the correct environment: an interactive root shell in the plain distro base image. It does not apply `setup`, and it discards the container on `exit`. Before you announce a release, do these steps at least once per distro:

1. Open a portal for the distro.
2. Paste the snippet from your generated `install.html`. It adds your published repository and runs `apt install <your-package>` (or `dnf install`, `zypper install`, or `pacman -S`).
3. Run the binary.

## Trust is in the developer, not the channel

When you ship a third-party repository, answer this question first: "Why should a user trust me as the package provider?"

The trust decision is not about the distribution channel. Users trust *you*, the developer, or they do not. If they trust you, they will use a language package manager (`cargo install`, `npm install`, `pip install`), run your `curl | sh`, or add your repository. If they do not, none of those work either.

OmniPackage changes nothing here. It is open source ([`omnipackage-rs`](https://github.com/omnipackage/omnipackage-rs)) and only drives the standard Linux packaging tools: `rpmbuild`, `debuild`, `makepkg`, `gpg`, and `createrepo_c`. The `.deb`, `.rpm`, or `.pkg.tar.zst` contains your code, your build script, and your dependencies. The GPG key and the bucket are yours. OmniPackage generates the install page from your configuration.
