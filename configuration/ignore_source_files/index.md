# `ignore_source_files`

`ignore_source_files` is a list of patterns that exclude files and directories from the source tree before OmniPackage stages it into the build container. Applies equally to RPM, DEB, and pacman builds.

```yaml
ignore_source_files:
  - .git
  - .env
  - .DS_Store
  - "*.log"
  - /build
  - /target
  - node_modules
```

## What it does

For each build, OmniPackage uses `rsync` to copy the project source into a working directory inside the container. The directory is `/root/rpmbuild/SOURCES/<name>/` for RPM, `/output/build/` for DEB, and `/work/<name>/` for pacman. OmniPackage passes each pattern in `ignore_source_files` verbatim to that rsync as `--exclude=<pattern>`. Files that match a pattern never reach the container. They never end up in the source tarball that ships inside the RPM, or in the `debuild` working tree.

Two primary uses:

- **Keep build artifacts out of the package source.** Prior local builds (`/build`, `/dist`, `/target`, `node_modules`) bloat the staged tree. They can also confuse the in-container build because they collide with the files that it produces.
- **Keep secrets out.** `.env` typically holds the GPG key and S3 credentials. The final package contains only the files that your spec, `debian/`, or `PKGBUILD` recipes install, so a stray `.env` will not ship on its own. But it sits in the container's working tree, and anything that the build script runs can read it. That is a hazard if a script bakes it into a generated configuration or copies the tree elsewhere. The init templates exclude `.env`. Do the same in a configuration that you write from scratch.

## Pattern syntax

Patterns are rsync exclude filters. They are similar to gitignore patterns, but not identical:

| Pattern     | Matches                                                              |
| ----------- | -------------------------------------------------------------------- |
| `name`      | Any file or directory called `name`, at any depth                    |
| `/name`     | A file or directory called `name` only at the source root (anchored) |
| `*.ext`     | Any file with that extension, at any depth (basename glob)           |
| `dir/*.tmp` | `*.tmp` files directly inside any `dir/`                             |

`*` does not cross `/` boundaries (standard rsync). Use only the four shapes above. Other patterns (`**`, character classes) are valid in rsync but inconsistent across versions.

## Defaults from `omnipackage init`

`omnipackage init` writes a starter `ignore_source_files` list that matches the detected project type. Common to every type:

```yaml
- .git
- .env
- .DS_Store
- "*.log"
```

Per-type additions:

| Project type        | Adds                            |
| ------------------- | ------------------------------- |
| `rust`              | `/target`                       |
| `cmake`, `cpp`, `c` | `/build`                        |
| `electron`, `tauri` | `node_modules`, `/dist`, `/out` |
| `ruby`              | `/vendor`, `/tmp`               |
| `crystal`           | `/lib`, `/bin`                  |

These are initial lists. Extend them as the project grows. In real projects, [`mpz`](https://github.com/olegantonyan/mpz/blob/master/.omnipackage/config.yml) excludes `/build`, and [`omnipackage-rs`](https://github.com/omnipackage/omnipackage-rs/blob/master/.omnipackage/config.yml) excludes `/target`.
