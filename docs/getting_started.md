---
description: "Install OmniPackage and build the bundled C example end-to-end: your first signed RPM, DEB, and pacman packages from one config.yml."
---

# Get started

Install the CLI and build the bundled C example end-to-end.

## Install the CLI

Options:

1. OmniPackage repositories (recommended): [x86_64]({{ agent_public_install_url }}) · [aarch64]({{ agent_public_install_aarch64_url }})
2. [AUR](https://aur.archlinux.org/packages/omnipackage): Arch alternative, for example `yay -S omnipackage`
3. [Source]({{ agent_github_url }}): requires Rust 1.95+

Make sure that the CLI is installed:

```
omnipackage --version
```

If the binary is on `$PATH`, the command prints `omnipackage <version>`.

## Build the example project

Clone the [examples repository](https://github.com/omnipackage/examples). Then go to the C sample that uses a Makefile:

```
git clone https://github.com/omnipackage/examples.git && cd examples/c_makefile
```

Generate a GPG key. To reuse a key that you already have, see [Sign packages](guides/signing.md).

```
echo "GPG_KEY=$(omnipackage gpg generate --name 'Your Name' --email 'you@example.com' --format base64)" >> .env
```

The command ASCII-armors the key, then encodes it in base64 so that it fits in an environment variable with no newline escapes.

OmniPackage reads `.env` from the project root by default. To use a different file, set `--env-file`. `.env` now holds your private GPG key. Keep it out of version control. The examples repository already excludes it from Git.

The `.` argument is the project root that contains `.omnipackage/config.yml`. Run `release`:

```
omnipackage release .
```

The build log streams for each distro in `.omnipackage/config.yml`.

The command writes local repositories to `~/omnipackage-examples-repos/c_makefile`. Open `install.html` there in a browser for copy-paste install instructions per distro. The directory also holds `install.sh` and `install.json`. `install.sh` detects the distro of the machine and installs the package in one step. `install.json` has the same data for automation (see [Install page](guides/install_page.md)). The path comes from the `repositories` block in `.omnipackage/config.yml`. OmniPackage uses the first entry by default.

## Next steps

### Switch to S3 for production

Local repositories are for tests. Production usually uses S3. The example configuration already includes an S3 block. Select it by name:

```
omnipackage release . --repository "Example bucket"
```

### How secrets flow

You declare secrets in `config.yml` with `${...}`, and OmniPackage gets their values from the environment. `config.yml` declares what is needed. `.env`, another env file, or the process environment holds the values. There are no hidden env settings.
