---
description: "Overview of OmniPackage's `.omnipackage/config.yml`: every top-level key (builds, repositories, secrets, version_extractors, image_caches, ignore_source_files) with links to detailed reference pages."
---

# Configuration

OmniPackage reads `.omnipackage/config.yml` from the project root. This section documents every top-level key.

## Top-level keys

| Key | Required | Purpose |
|-----|----------|---------|
| [`version_extractors`](version_extractors.md) | yes | How to get the package version |
| [`builds`](builds.md) | yes | Per-distro build configuration |
| [`repositories`](repositories.md) | no | Where to publish built packages |
| [`image_caches`](image_caches.md) | no | Cached container images to speed up builds |
| [`secrets`](secrets.md) | no | Environment-variable substitution into `config.yml` |
| [`ignore_source_files`](ignore_source_files.md) | no | Patterns for files to exclude from the staged source tree |

## Environment substitution

Any string in `config.yml` can reference an environment variable as `${VAR}`. OmniPackage does not recognize `$VAR` or default values. The process environment has priority over `.env`. OmniPackage reads `.env` from the current directory. To use a different file, add `--env-file <path>`. A variable defined in neither becomes an empty string. OmniPackage reads only the variables that `config.yml` references.

A `.env` file is the recommended default. It keeps every value in one place, and you can use it locally and as a single CI secret. In CI you can also pass values directly through the runner's environment, which makes per-secret rotation easier. The two styles mix freely.

For a minimal complete configuration, see the [`c_makefile` example]({{ examples_github_url }}/blob/master/c_makefile/.omnipackage/config.yml).
