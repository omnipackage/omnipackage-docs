# Configuration

OmniPackage reads `.omnipackage/config.yml` from the project root. This section documents every top-level key.

## Top-level keys

| Key                                                                                              | Required | Purpose                                                   |
| ------------------------------------------------------------------------------------------------ | -------- | --------------------------------------------------------- |
| [`version_extractors`](https://docs.omnipackage.org/configuration/version_extractors/index.md)   | yes      | How to get the package version                            |
| [`builds`](https://docs.omnipackage.org/configuration/builds/index.md)                           | yes      | Per-distro build configuration                            |
| [`repositories`](https://docs.omnipackage.org/configuration/repositories/index.md)               | no       | Where to publish built packages                           |
| [`image_caches`](https://docs.omnipackage.org/configuration/image_caches/index.md)               | no       | Cached container images to speed up builds                |
| [`secrets`](https://docs.omnipackage.org/configuration/secrets/index.md)                         | no       | Environment-variable substitution into `config.yml`       |
| [`ignore_source_files`](https://docs.omnipackage.org/configuration/ignore_source_files/index.md) | no       | Patterns for files to exclude from the staged source tree |

## Environment substitution

Any string in `config.yml` can reference an environment variable as `${VAR}`. OmniPackage does not recognize `$VAR` or default values. The process environment has priority over `.env`. OmniPackage reads `.env` from the current directory. To use a different file, add `--env-file <path>`. A variable defined in neither becomes an empty string. OmniPackage reads only the variables that `config.yml` references.

A `.env` file is the recommended default. It keeps every value in one place, and you can use it locally and as a single CI secret. In CI you can also pass values directly through the runner's environment, which makes per-secret rotation easier. The two styles mix freely.

For a minimal complete configuration, see the [`c_makefile` example](https://github.com/omnipackage/examples/blob/master/c_makefile/.omnipackage/config.yml).
