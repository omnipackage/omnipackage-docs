# `repositories`

Each entry describes one target where OmniPackage publishes packages. `publish` and `release` select one with `--repository <name>`. If you do not give this option, OmniPackage uses the first entry.

## Common keys

| Key                      | Required | Description                                                                                                                                                                 |
| ------------------------ | -------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `name`                   | yes      | Human-readable identifier for `--repository`                                                                                                                                |
| `provider`               | yes      | `s3` or `localfs`                                                                                                                                                           |
| `gpg_private_key_base64` | yes      | Base64-wrapped ASCII-armored private key. Usually `${GPG_KEY}`                                                                                                              |
| `package_name`           | yes      | Package name rendered into the install page and used as the project slug under `path_in_bucket`                                                                             |
| `retain_packages`        | no       | Number of previously published packages kept per distro, on top of each new build. The default `0` keeps only the latest build. See [Package retention](#package-retention) |

Extra keys on a repository entry pass through as template variables for the [custom install page](https://docs.omnipackage.org/guides/install_page/#custom-install-page), like [custom fields](https://docs.omnipackage.org/configuration/builds/#custom-fields) on build entries.

## Provider: `localfs`

The `localfs` provider writes the repository tree to a host directory instead of a bucket. The result is the same standard repository, and you do not need S3. Use it for tests, installs on the same machine, and self-hosted repositories.

```yaml
- name: Local test
  provider: localfs
  localfs:
    path: /tmp/omnipackage-repos
  gpg_private_key_base64: "${GPG_KEY}"
```

See [Publish to a local directory](https://docs.omnipackage.org/guides/localfs_repository/index.md) for the files that OmniPackage writes and how to serve them.

## Provider: `s3`

Uploads to an S3 bucket or any S3-compatible storage.

| Key                    | Required | Description                                                                                                                 |
| ---------------------- | -------- | --------------------------------------------------------------------------------------------------------------------------- |
| `bucket`               | yes      | Bucket name                                                                                                                 |
| `endpoint`             | yes      | Full S3 endpoint URL                                                                                                        |
| `access_key_id`        | yes      | Usually `${...}` from the environment                                                                                       |
| `secret_access_key`    | yes      | Usually `${...}` from the environment                                                                                       |
| `region`               | no       | Region string. The default is `auto`. Some providers require it                                                             |
| `path_in_bucket`       | no       | Subdirectory prefix inside the bucket                                                                                       |
| `bucket_public_url`    | no       | Public URL base used in the generated install page                                                                          |
| `force_path_style`     | no       | The default is `false`. For MinIO and some R2 or B2 setups, set `true`                                                      |
| `cloudflare_zone_id`   | no       | Zone ID to purge after upload. Requires `cloudflare_api_token`. If you set only one of the two keys, OmniPackage ignores it |
| `cloudflare_api_token` | no       | API token used for the purge. Requires `cloudflare_zone_id`                                                                 |

See [Publish to S3](https://docs.omnipackage.org/guides/s3_repository/index.md) for an end-to-end walkthrough.

## Package retention

`retain_packages` sets how many previously published packages OmniPackage keeps per distro, in addition to the new build. With `retain_packages: 3`, each `publish` or `release` keeps the three most recent `.deb`, `.rpm`, or `.pkg.tar.zst` files per distro, plus the new build. It removes the older files. The default `0` keeps only the latest build.

On each run, before OmniPackage uploads the new package:

1. OmniPackage fetches the existing packages from the target.
1. OmniPackage keeps the N most recent packages by modification time. It prunes the older packages.
1. OmniPackage uploads the new package, regenerates the metadata, and deletes the pruned packages from the backend (bucket or local path).

The count is per distro and per package type, and includes nested subdirectories. OmniPackage does not upload the kept packages again.

## Concurrent publishes

If the S3 endpoint supports `If-Match`, OmniPackage updates the [install page files](https://docs.omnipackage.org/guides/install_page/index.md) with conditional writes and retries them on conflict. OmniPackage automatically does a check for `If-Match` support. If the endpoint does not support it, the last writer wins and OmniPackage gives a warning. The repository metadata (`repodata/`, `Packages.gz`, the pacman database) does not have this protection. Run publishes to the same repository one at a time. In GitHub Actions, use a [`concurrency` group](https://docs.omnipackage.org/guides/cicd/#the-shared-workflow).

```yaml
- name: Releases
  provider: s3
  retain_packages: 3
  s3:
    bucket: my-bucket
    endpoint: https://s3.example.com
  gpg_private_key_base64: "${GPG_KEY}"
  package_name: myapp
```
