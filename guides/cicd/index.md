# CI/CD integration

Run `omnipackage release` from CI so every push, tag, or other trigger produces signed packages. For GitLab, see [GitLab CI](https://docs.omnipackage.org/guides/gitlab_ci/index.md).

## GitHub Actions

This is a suggested setup, adapted from [`mpz`](https://github.com/olegantonyan/mpz). The reference workflows in [`mpz/.github/workflows`](https://github.com/olegantonyan/mpz/tree/master/.github/workflows) are four files:

| File                            | Trigger                    | Purpose                                  |
| ------------------------------- | -------------------------- | ---------------------------------------- |
| `_omnipackage.yml`              | `workflow_call`            | Reusable release pipeline                |
| `omnipackage-next.yml`          | Push to `master`           | Rolling **next** channel                 |
| `omnipackage-stable.yml`        | GitHub `release` published | **Stable** channel from a tagged release |
| `refresh-omnipackage-cache.yml` | Monthly cron + manual      | Re-primes the container image cache      |

The trigger wrappers set when to release. The shared workflow sets how to release. The two channels differ only in which `repositories:` entry they publish to and which `version_extractor` they use.

The split into dev packages on every push to `master` and stable packages on each tagged release is optional. A single workflow that publishes to a single `repositories:` entry works just as well. Drop the wrapper you do not need.

### Install the CLI

Every job needs the `omnipackage` binary. The preferred method is the GitHub Action:

```yaml
- uses: omnipackage/omnipackage-rs@stable   # @master for master builds
```

The action works on Ubuntu runners only. It detects the CPU architecture (x86_64 or aarch64) automatically. The channel comes from the pinned ref. `@master` installs the master channel. Any other ref, including a version tag, installs the latest stable. The action has one output, `version`. The workflows below use this.

Alternatively, add the apt repository directly. Use it on non-GitHub CI, or to pin an exact channel:

```yaml
- name: Install omnipackage
  run: |
    echo 'deb https://repositories.omnipackage.org/omnipackage-rs/master/ubuntu_24.04 stable/' | sudo tee /etc/apt/sources.list.d/omnipackage_omnipackage.list
    curl -fsSL https://repositories.omnipackage.org/omnipackage-rs/master/ubuntu_24.04/stable/Release.key | gpg --dearmor | sudo tee /etc/apt/trusted.gpg.d/omnipackage_omnipackage.gpg > /dev/null
    sudo apt-get update
    sudo apt-get install omnipackage
```

### The shared workflow

`_omnipackage.yml` takes two inputs and runs two jobs:

```yaml
on:
  workflow_call:
    inputs:
      repository:
        required: true
        type: string
      version_extractor:
        required: true
        type: string

jobs:
  list-distros:
    runs-on: ubuntu-24.04
    outputs:
      distros: ${{ steps.get-distros.outputs.distros }}
    steps:
      - uses: omnipackage/omnipackage-rs@stable
      - uses: actions/checkout@v6
      - id: get-distros
        run: echo "distros=$(omnipackage info --list-distros . --format json)" >> "$GITHUB_OUTPUT"

  release:
    needs: [list-distros]
    runs-on: ubuntu-24.04
    concurrency:
      group: omnipackage-${{ inputs.repository }}-${{ matrix.distro }}
      cancel-in-progress: false
    strategy:
      fail-fast: false
      matrix:
        distro: ${{ fromJson(needs.list-distros.outputs.distros) }}
    steps:
      - uses: omnipackage/omnipackage-rs@stable
      - uses: actions/checkout@v6
      - run: echo "${{ secrets.OMNIPACKAGE_DOTENV }}" > .env
      - run: omnipackage release . --build-dir $RUNNER_TEMP --repository "${{ inputs.repository }}" --distros "${{ matrix.distro }}" --version-extractor "${{ inputs.version_extractor }}" --image-cache github
```

Field notes:

- `list-distros` emits a JSON array of distro IDs that `fromJson()` expands into the `release` matrix. If you add a build target to `config.yml`, the matrix widens automatically.
- `concurrency.group` keyed on `(repository, distro)` with `cancel-in-progress: false` queues same-channel runs, so they do not race. Concurrent writers corrupt repository metadata (`Release`, `Packages.gz`, `repodata/`).
- `fail-fast: false` lets one distro's failure leave the other distros' packages published.
- `--image-cache github` references the `image_caches:` entry below.

### Stable vs next triggers

Two thin wrappers pick *when* and *which channel*.

**Next**: `omnipackage-next.yml` runs on every push to `master`:

```yaml
name: Release packages - next

on:
  workflow_dispatch:
  push:
    branches: [master]

jobs:
  run:
    uses: ./.github/workflows/_omnipackage.yml
    secrets: inherit
    with:
      repository: "Linux packages - next"
      version_extractor: "git"
```

`version_extractor: "git"` derives a unique, monotonic version from the commit. Swap `push:` for `workflow_run:` to publish only from green CI commits.

**Stable**: `omnipackage-stable.yml` runs only when a GitHub release is published:

```yaml
name: Release packages - stable

on:
  workflow_dispatch:
  release:
    types: [published]

jobs:
  run:
    uses: ./.github/workflows/_omnipackage.yml
    secrets: inherit
    with:
      repository: "Linux packages - stable"
      version_extractor: "stable"
```

Drafts and pre-releases do not trigger. `version_extractor: "stable"` reads the version from the GitHub release tag. For alternatives, see [version_extractors](https://docs.omnipackage.org/configuration/version_extractors/index.md). Both wrappers also accept `workflow_dispatch` for re-runs without a new tag.

`secrets: inherit` is required. Without it, `OMNIPACKAGE_DOTENV` is not visible to the called workflow.

### Prime the image cache

Without a primed cache, every release rebuilds each per-distro container from scratch (minutes per distro). With a cache, `build` starts from a registry pull.

`refresh-omnipackage-cache.yml` re-primes monthly and on demand. It has the same `list-distros` job. The second job swaps `release` for `prime`:

```yaml
on:
  workflow_dispatch:
  schedule:
    - cron: '44 6 1 * *'

permissions:
  packages: write

jobs:
  # list-distros: same as _omnipackage.yml

  image_cache:
    needs: [list-distros]
    runs-on: ubuntu-24.04
    strategy:
      fail-fast: false
      matrix:
        distro: ${{ fromJson(needs.list-distros.outputs.distros) }}
    steps:
      - uses: omnipackage/omnipackage-rs@stable
      - uses: actions/checkout@v6
      - run: echo "${{ secrets.OMNIPACKAGE_DOTENV }}" > .env
      - run: omnipackage prime . --image-cache github --distros "${{ matrix.distro }}"
```

- `permissions: packages: write` lets `GITHUB_TOKEN` push images to GHCR. The default is read-only.
- `cron: '44 6 1 * *'` runs 06:44 UTC on the 1st of each month. Off-the-hour minutes avoid scheduler throttling.
- When distro base images receive security updates, the `setup` script changes, or the toolchain in `setup` changes, re-prime the cache. The monthly cron catches the first case. For the other cases, trigger the workflow manually.

This is the matching `image_caches:` entry:

```yaml
image_caches:
  - name: github
    provider: registry
    image_tag: omnipackage-cache
    registry:
      url: ghcr.io
      namespace: ${GITHUB_REGISTRY_NAMESPACE}
      username: ${GITHUB_REGISTRY_USERNAME}
      password: ${GITHUB_REGISTRY_PASSWORD}
```

The three `GITHUB_REGISTRY_*` environment variables come from the `.env` blob.

### Secrets

`OMNIPACKAGE_DOTENV` is a convenience. Paste the entire local `.env` into one multi-line GitHub Actions secret. Write it back verbatim in CI. You then rotate secrets in one place. The plain pattern works equally well: one secret per environment variable, exposed through `env:` on the step. You can mix the two patterns.

`.env` lives in `$GITHUB_WORKSPACE` and is discarded with the runner. It is not uploaded as an artifact. The build container cannot see it unless `config.yml` explicitly maps it.
