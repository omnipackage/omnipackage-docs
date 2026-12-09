---
description: Publish to a local directory with the localfs provider. It writes the same signed DEB, RPM, and pacman repository tree as S3, but to a path instead of a bucket. S3 is not required.
---

# Publish to a local directory

S3 is not mandatory. The `localfs` provider writes the same signed repository tree to a directory on the host. It does not upload the tree to a bucket. The output is a standard DEB, RPM, or pacman repository, identical to what an S3 target produces.

Use it to:

- inspect exactly what `publish` generates,
- install on the same machine without any server,
- self-host behind a web server or shared mount you already run.

## Configuration

```yaml
- name: Local
  provider: localfs
  gpg_private_key_base64: "${GPG_KEY}"
  package_name: "sample-project"
  localfs:
    path: "${HOME}/sample-project-repo"
```

`path` is the only `localfs` key. OmniPackage expands environment placeholders such as `${HOME}` from the [env file](../configuration/secrets.md). If the directory does not exist, OmniPackage creates it.

## What gets written

Each distro lands in its own subdirectory, named by the [distro id](../distros.md), with the package, the signed native repository metadata, and the public key. The generated [install page](install_page.md) and its sibling files sit at the root:

```
sample-project-repo/
├── install.html      # human-facing install page
├── install.sh        # one-line installer, detects the distro
├── install.json      # per-distro data, machine-readable
├── badge.svg         # repo status badge
├── fedora_42/
│   ├── sample-project.repo
│   ├── repodata/
│   └── sample-project-1.0-1.x86_64.rpm
├── debian_12/
│   └── stable/
│       ├── Release
│       ├── Release.key
│       ├── Packages.gz
│       └── sample-project_1.0_amd64.deb
└── arch/
    ├── public.key
    ├── sample-project.db.tar.gz
    └── sample-project-1.0-1-x86_64.pkg.tar.zst
```

## Inspect and install locally

For the per-distro install snippets, open `install.html` in a browser. To detect the distro and install in one step, run `install.sh`. `install.json` carries the same data for scripts. Because `localfs` has no public URL, the snippets point at `path` on disk, so they work as-is when you install on the same machine.

## Self-host the repository

The directory is a complete, standard repository. To serve it over the network, point any static web server (nginx, Caddy, `python -m http.server`) at `path`. As an alternative, place it on an NFS or SMB share. Package managers consume it like any other repository.

The generated `install.html` links use the on-disk `path`, not your server's URL. For a networked repository, give consumers the repository URL directly. For a turnkey public repository with an install page that points to the public URL, an [S3-compatible backend](s3_repository.md) is simpler. This includes self-hosted MinIO, which speaks the same S3 API.

## Retention

[`retain_packages`](../configuration/repositories.md#package-retention) works the same as for S3. Each `publish` or `release` keeps the new build and the N most recent packages per distro. It prunes the other packages from `path`.
