---
description: "`image_caches` reference: pre-built container images that skip the slow `setup` stage on every build."
---

# `image_caches`

Each build target pulls a container image. Image caches store prepared images in a registry or locally. A prepared image is the distro base plus everything that `setup` installs. Later builds start from this snapshot and skip `setup` entirely.

[`prime`](../cli/prime.md) fills the cache. `build`, `publish`, and `release` use it with `--image-cache <name>`. If the named cache is configured but not yet primed, the container runtime fails to pull it. Run `prime` first.

## Providers

### `registry`

Push cached images to any OCI-compatible container registry, for example GHCR, Docker Hub, GitLab Registry, or self-hosted Harbor.

```yaml
image_caches:
  - name: my-cache
    provider: registry
    image_tag: omnipackage-cache
    registry:
      url: ghcr.io
      namespace: myorg
      username: ${REGISTRY_USER}
      password: ${REGISTRY_TOKEN}
```

The full image reference is `<url>/<namespace>/<distro_id>:<image_tag>`, for example `ghcr.io/myorg/fedora_42:omnipackage-cache`. There is one image per distro, and all images use the same `image_tag`.

### `local`

Snapshot the image into the container runtime's local store. This provider uses no registry and pushes no images. Use it for quick local iteration, to skip `setup` on later runs.

```yaml
image_caches:
  - name: local
    provider: local
    image_tag: omnipackage-cache
```

## GitHub Container Registry (ghcr.io)

GHCR is free and integrated with GitHub Actions. It is the most common CI target and the most common source of credential confusion. Two cases:

### From GitHub Actions: `GITHUB_TOKEN`

Inside a workflow, the auto-injected `GITHUB_TOKEN` can push to and pull from GHCR. You do not need a PAT. The job must declare write access:

```yaml
permissions:
  packages: write
```

The default for modern repositories is read-only. This is enough to pull but not to push, so `prime` fails without `write`. In the workflow step, pass the values into `.env` so `${...}` substitution in `config.yml` can read them:

{% raw %}
```yaml
- run: |
    echo "GITHUB_REGISTRY_USERNAME=${{ github.actor }}" >> .env
    echo "GITHUB_REGISTRY_PASSWORD=${{ secrets.GITHUB_TOKEN }}" >> .env
    echo "GITHUB_REGISTRY_NAMESPACE=${{ github.repository_owner }}" >> .env
```
{% endraw %}

`GITHUB_TOKEN` is ephemeral. Its scope is the workflow run, so you do not need to rotate it.

### Outside Actions (local dev, other CI): Personal Access Token

`GITHUB_TOKEN` only exists inside a GitHub Actions runner. To `prime` from your laptop or other CI, use a **classic Personal Access Token** with `write:packages` and `read:packages` scopes. Fine-grained tokens do not currently cover GHCR. Create it at GitHub → Settings → Developer settings → Personal access tokens → **Tokens (classic)**. Then paste it into your local `.env`:

```sh
GITHUB_REGISTRY_USERNAME=your-github-username
GITHUB_REGISTRY_PASSWORD=ghp_xxxxxxxxxxxxxxxxxxxx
GITHUB_REGISTRY_NAMESPACE=your-github-username   # or an org you have package-write on
```

The same environment variable names work in both cases. Only the source of the token is different.

### `namespace`: organization or personal account

A GitHub user or an organization owns each GHCR image. `namespace` is whichever one owns the package:

- Personal repository or personal-account `prime`: `namespace` is your GitHub username. In personal-repository workflows, {% raw %}`${{ github.repository_owner }}`{% endraw %} resolves to this value.
- Organization-owned repository: `namespace` is the organization name. The token (`GITHUB_TOKEN` or PAT) needs `packages: write` on the packages of the organization.

If you prime a project from both organization-owned CI and contributor forks, declare two `image_caches:` entries, one per namespace. At run time, select one with `--image-cache <name>`. [`omnipackage-rs/.omnipackage/config.yml`](https://github.com/omnipackage/omnipackage-rs/blob/master/.omnipackage/config.yml) does this with `github` and `github_personal` entries.

## Real-world references

- [`mpz`](https://github.com/olegantonyan/mpz/blob/master/.omnipackage/config.yml): single `github` entry, primed monthly from GitHub Actions with `GITHUB_TOKEN`.
- [`omnipackage-rs`](https://github.com/omnipackage/omnipackage-rs/blob/master/.omnipackage/config.yml): two entries, `github` and `github_personal`, for organization and contributor-fork workflows.

The related CI setup (`refresh-omnipackage-cache.yml`, `permissions: packages: write`, the step that writes `.env`) is in the [CI/CD integration guide](../guides/cicd.md#prime-the-image-cache). For the GitLab Container Registry, see [GitLab CI](../guides/gitlab_ci.md#image-cache-on-gitlab-container-registry).
