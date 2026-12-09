---
description: "`version_extractors` reference: strategies that produce the version string stamped into each built RPM, DEB, or pacman package."
---

# `version_extractors`

A version extractor produces the version string stamped into the built package. At least one is required. `release` and `build` select one with `--version-extractor <name>`. The first entry is the default.

## Providers

### `file`

Reads a file and applies a regex to extract the version.

```yaml
version_extractors:
  - name: version_file
    provider: file
    file:
      file: VERSION
      regex: '^(.+)$'
```

### `shell`

Runs a shell command. The trimmed stdout is the version.

```yaml
version_extractors:
  - name: git_tag
    provider: shell
    shell:
      command: "git describe --tags --abbrev=0"
```

### `constant`

Hardcoded version string.

```yaml
version_extractors:
  - name: fixed
    provider: constant
    constant:
      version: "1.0.0"
```

## Failure behavior

An extractor failure stops the command. `file` fails when it cannot read the file, or when the regex is invalid or does not match. The regex runs over the whole file. The version is capture group 1 of the first match. `shell` runs the command with `sh -c` in the project root and fails on a nonzero exit.
