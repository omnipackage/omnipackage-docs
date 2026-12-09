# Sign packages

OmniPackage uses a GPG private key to sign every published `.deb`, `.rpm`, and `.pkg.tar.zst` package. It also signs this repository metadata:

- DEB: `Release` and `InRelease`
- RPM: `repomd.xml`
- pacman: the signed `.db.tar.gz` database, plus a detached `.sig` for each package

End users import the corresponding public key once, when they add the repository. `apt`, `dnf`, `zypper`, and `pacman` reject any package or metadata file with a signature that is not valid. The key is what makes a published repository trustable.

`config.yml` references the key as base64-wrapped ASCII armor, normally through `${GPG_KEY}`. OmniPackage substitutes this value from a `.env` file or from the process environment. By default, the `.env` file is in the project root. To use a different file, use `--env-file <path>`.

```yaml
repositories:
  - name: my-repo
    provider: s3
    gpg_private_key_base64: "${GPG_KEY}"
    # ...
```

The rest of this page shows how to get that `GPG_KEY` value. You can generate a new key, export a key from your GPG keyring, or convert a key between formats.

Keep the key secret and back it up

The private key is the trust anchor for your repository. Treat it like any other production secret. Never commit it. Restrict access to it. Keep at least one backup in a safe location, for example a password manager or encrypted offline storage. **If you lose it, you cannot sign updates with the same key.** If you sign future releases with a *new* key, `apt`, `dnf`, and `zypper` on each user's system reject the updates with a signature-mismatch error. Before updates resume, each user must manually import the new public key, or remove and re-add the repository.

## Generate a new key

```sh
omnipackage gpg generate --name "Your Name" --email you@example.com --format base64
```

This prints a single base64 line to stdout. Append it to `.env`:

```sh
echo "GPG_KEY=$(omnipackage gpg generate --name 'Your Name' --email you@example.com --format base64)" >> .env
```

What the command does:

- Generates an RSA 4096-bit keypair with no expiration date.
- Sets no passphrase: the build runs unattended, with no interactive prompt.
- Prints only the private key. OmniPackage derives the public key from it on every publish, so you do not need to track them separately.
- Runs in a temporary, isolated `GNUPGHOME`. It never touches your real `~/.gnupg`.

The same key signs packages and repository metadata for the lifetime of the repository. If you rotate the key, every current user must re-import the new public key. Generate the key one time and keep the `.env` value safe.

## Use a key you already have

To reuse a GPG key that you already have, export it from your keyring. Then feed it through `omnipackage gpg convert`.

### 1. Find the key ID

```sh
gpg --list-secret-keys --keyid-format=long
```

Note the `sec` line's key ID. It is the long hex value after `rsa<bits>/`.

### 2. Remove the passphrase, if any

OmniPackage cannot use a passphrased key. There is no interactive prompt during a build. Strip the passphrase first:

```sh
gpg --edit-key <KEY_ID>
> passwd
# enter the current passphrase, then leave the new passphrase empty
> save
```

To keep your everyday key passphrased, **do not** do this on it. Instead, generate a dedicated unprotected signing subkey. Or generate a fresh key with `omnipackage gpg generate` (above). Use that key only to sign packages.

### 3. Export the private key as ASCII armor

```sh
gpg --armor --export-secret-keys <KEY_ID> > signing-key.asc
```

The result is a multi-line `-----BEGIN PGP PRIVATE KEY BLOCK-----` block.

### 4. Convert to base64 and put it in `.env`

```sh
echo "GPG_KEY=$(omnipackage gpg convert signing-key.asc)" >> .env
rm signing-key.asc
```

After the key is in `.env`, delete `signing-key.asc`. There is no reason to keep two copies of the secret on disk.

## Convert between formats

`omnipackage gpg convert` round-trips between two key encodings:

| Format   | What it is                                                                  | Where it is used                                                             |
| -------- | --------------------------------------------------------------------------- | ---------------------------------------------------------------------------- |
| `pem`    | Plain ASCII armor (`-----BEGIN PGP PRIVATE KEY BLOCK-----`...). Multi-line. | What `gpg --armor --export-secret-keys` produces. Human-readable.            |
| `base64` | The PEM block, base64-encoded into one line of ASCII.                       | What `config.yml` expects in `gpg_private_key_base64`. You put it in `.env`. |

Why base64? ASCII-armored PGP keys contain newlines. Newlines do not survive `.env` files, GitHub Actions secrets, or shell `export VAR=...`. Multi-line GitHub Actions secrets work, but they are fragile. Base64 collapses the whole thing into a single line of `[A-Za-z0-9+/=]`, which round-trips cleanly through every layer between your laptop and the build container.

```sh
# pem → base64 (typical: prepare for .env); pem in, base64 out are the defaults
omnipackage gpg convert signing-key.asc

# base64 → pem (typical: inspect or re-import)
omnipackage gpg convert key.b64 --input-format base64 --output-format pem | gpg --import

# stdin works too
cat signing-key.asc | omnipackage gpg convert --input-format pem --output-format base64
```

The conversion is loss-free: when you decode the base64 form, you get exactly the original ASCII-armored block.
