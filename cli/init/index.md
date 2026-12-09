# `omnipackage init`

Scaffold `.omnipackage/` for a project that doesn't yet have one. `init` detects the project type from manifest files, for example `Cargo.toml`, `go.mod`, or `package.json`. Then it writes a starter `config.yml`, an RPM `specfile.spec.liquid`, the Debian `control`, `changelog`, `compat`, and `rules` templates, and a pacman `PKGBUILD.liquid`. It pre-fills them with the package name, maintainer, and version-extractor defaults.

```text
omnipackage init [path] [flags]
```

`path` defaults to `.`. `init` keeps the files that are already in `.omnipackage/` unless `--force` is set.

## Flags

| Flag                    | Default                                                    | Description                                                                                                                                                                                                                                                                         |
| ----------------------- | ---------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `<path>`                | `.`                                                        | Project root that will receive `.omnipackage/`                                                                                                                                                                                                                                      |
| `--type <id>`           | autodetected from manifests                                | Override the project type. One of `rust`, `go`, `python`, `ruby`, `crystal`, `c`, `cpp`, `cmake`, `electron`, `tauri`, `generic`                                                                                                                                                    |
| `--package-name <name>` | manifest value, else directory basename                    | Package name. OmniPackage slugifies it for use in paths                                                                                                                                                                                                                             |
| `--maintainer <name>`   | `git config user.name`, then `$USER`, then `Unknown`       | Maintainer name written into changelog and control files                                                                                                                                                                                                                            |
| `--email <addr>`        | `git config user.email`, else `unknown@example.com`        | Maintainer email                                                                                                                                                                                                                                                                    |
| `--homepage <url>`      | manifest value, else `https://example.com`                 | Project homepage                                                                                                                                                                                                                                                                    |
| `--description <text>`  | manifest value, else `<package> packaged with omnipackage` | Short package description                                                                                                                                                                                                                                                           |
| `--retain-packages <n>` | `0`                                                        | Value written to every scaffolded `repositories:` entry. OmniPackage keeps this many previously published packages per distro on top of each new build (`0` = only the latest). See [Package retention](https://docs.omnipackage.org/configuration/repositories/#package-retention) |
| `--force`               | off                                                        | Overwrite files in `.omnipackage/`                                                                                                                                                                                                                                                  |
| `--dry-run`             | off                                                        | Print the planned files, but do not write them                                                                                                                                                                                                                                      |

## Project-type detection

`init` walks the project root and picks the first match (most specific first):

| Marker                                              | Type       |
| --------------------------------------------------- | ---------- |
| `src-tauri/Cargo.toml`                              | `tauri`    |
| `Cargo.toml`                                        | `rust`     |
| `shard.yml`                                         | `crystal`  |
| `go.mod`                                            | `go`       |
| `Gemfile` or any `*.gemspec`                        | `ruby`     |
| `package.json`                                      | `electron` |
| `pyproject.toml`, `requirements.txt`, or any `*.py` | `python`   |
| `CMakeLists.txt`                                    | `cmake`    |
| `*.cpp`, `*.cc`, or `*.cxx`                         | `cpp`      |
| `*.c`                                               | `c`        |
| anything else                                       | `generic`  |

Pass `--type` to override the autodetected value.

## Default version extractor per type

Each scaffolded `config.yml` ships with a `version_extractors:` entry tuned to the project type:

| Type         | File                   | Regex                             |
| ------------ | ---------------------- | --------------------------------- |
| `rust`       | `Cargo.toml`           | `version = "(.+)"`                |
| `tauri`      | `src-tauri/Cargo.toml` | `version = "(.+)"`                |
| `go`         | `version.go`           | `Version = "(.+)"`                |
| `python`     | `main.py`              | `VERSION = "(.+)"`                |
| `ruby`       | `lib/<pkg>/version.rb` | `VERSION = "(.+)"`                |
| `crystal`    | `shard.yml`            | `version: (.+)`                   |
| `electron`   | `package.json`         | `"version": "(.+)"`               |
| `cmake`      | `CMakeLists.txt`       | `project\([^)]*VERSION ([0-9.]+)` |
| `c` or `cpp` | `version.h`            | `VERSION "(.+)"`                  |
| `generic`    | `VERSION`              | `^(\S+)$`                         |

If the project keeps its version somewhere else, edit the generated `config.yml`. See [`version_extractors`](https://docs.omnipackage.org/configuration/version_extractors/index.md).

## What gets written

Under `<path>/.omnipackage/`:

- `config.yml`: one `builds:` entry per distro family, with `setup`, `build`, and `install` blocks pre-filled for the project type.
- `specfile.spec.liquid`: RPM spec template.
- `deb/control.liquid`, `deb/changelog.liquid`, `deb/compat.liquid`, `deb/rules.liquid`: templates for the Debian source package.
- `PKGBUILD.liquid`: pacman build template (Arch, Manjaro).

`--dry-run` prints the same list but writes no files. If you're unsure what `init` will touch, run it first.

## After you run `init`

1. In `config.yml`, replace the placeholder `build:` and `install:` commands with the real build steps of the project.
1. Generate a GPG key or point to one that you have. See [`gpg generate`](https://docs.omnipackage.org/cli/gpg/index.md) and [Sign packages](https://docs.omnipackage.org/guides/signing/index.md).
1. Fill in a `repositories:` entry. See [`repositories`](https://docs.omnipackage.org/configuration/repositories/index.md).
1. Run [`omnipackage build`](https://docs.omnipackage.org/cli/build/index.md) to make sure that the scaffold compiles.
