---
description: Turn an S3-compatible bucket (Cloudflare R2, AWS S3, MinIO) into a public HTTPS repository for DEB, RPM, and pacman.
---

# Publish to S3

This end-to-end walkthrough shows how to turn an S3 bucket or any S3-compatible storage into a public DEB, RPM, and pacman repository.

If you have no preference, use **Cloudflare R2**. It is the most-tested provider here. Egress is free, so package downloads cost nothing. R2 also includes 10 GB of free storage.

## AWS S3

### 1. Create the bucket

In the S3 console, select **Create bucket**. Pick a region (for example, `eu-central-1`) and a globally-unique name. Leave "Block all public access" on for now. Step 3 turns off the necessary parts of it.

### 2. Create an IAM user with access keys

Access keys come from **IAM**, not S3. Do not use the root account.

1. In IAM, select **Users** → **Create user** (for example, `omnipackage-publisher`). Give the user programmatic access only, with no console login.
2. Attach an inline policy scoped to this single bucket:

    ```json
    {
      "Version": "2012-10-17",
      "Statement": [
        {
          "Effect": "Allow",
          "Action": ["s3:ListBucket", "s3:GetBucketLocation"],
          "Resource": "arn:aws:s3:::<bucket-name>"
        },
        {
          "Effect": "Allow",
          "Action": ["s3:PutObject", "s3:GetObject", "s3:DeleteObject", "s3:AbortMultipartUpload"],
          "Resource": "arn:aws:s3:::<bucket-name>/*"
        }
      ]
    }
    ```

3. Select **Security credentials** → **Create access key** → "Application running outside AWS". Copy both keys into your env file as `AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY`. AWS shows the secret only once, and you cannot get it again later.

From GitHub Actions, prefer OIDC with an IAM role over static keys.

### 3. Make objects publicly readable

S3 buckets are private by default behind two independent gates. Both gates must allow public reads.

**Block Public Access (BPA)** is the bucket-level master switch. Select **Permissions** → **Block public access (bucket settings)** → Edit. Uncheck:

- "Block public access to buckets and objects granted through *new* public bucket or access point policies"
- "Block public access to buckets and objects granted through *any* public bucket or access point policies"

Leave the two ACL boxes checked. Modern buckets use policies, not ACLs.

**Bucket policy** is the actual grant. On the same Permissions tab, select **Bucket policy** → Edit:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "PublicReadGetObject",
      "Effect": "Allow",
      "Principal": "*",
      "Action": "s3:GetObject",
      "Resource": "arn:aws:s3:::<bucket-name>/*"
    }
  ]
}
```

The `Resource` ARN ends in `/*` (objects), not the bare bucket. With both gates in place, objects are reachable at `https://<bucket-name>.s3.<region>.amazonaws.com/<key>`.

### 4. Repository configuration

```yaml
- name: AWS S3 eu-central-1
  provider: s3
  gpg_private_key_base64: "${GPG_PRIVATE_KEY_BASE64}"
  package_name: "sample-project"
  s3:
    bucket: omnipackage-repositories-891377066957-eu-central-1-an
    path_in_bucket: "sample-project"
    bucket_public_url: "https://omnipackage-repositories-891377066957-eu-central-1-an.s3.eu-central-1.amazonaws.com"
    endpoint: "https://s3.eu-central-1.amazonaws.com"
    access_key_id: "${AWS_ACCESS_KEY_ID}"
    secret_access_key: "${AWS_SECRET_ACCESS_KEY}"
    region: eu-central-1
    force_path_style: false
```

Field notes:

- `bucket_public_url`: the virtual-hosted REST endpoint (`https://<bucket>.s3.<region>.amazonaws.com`). It serves HTTPS once the bucket policy is in place. Do not use the `s3-website` endpoint (HTTP-only).
- `endpoint`: the regional S3 API endpoint, for example `https://s3.eu-central-1.amazonaws.com`.
- `region`: the actual AWS region. AWS requires it for SigV4. R2 uses `auto`, but AWS does not.
- `force_path_style: false`: AWS uses virtual-hosted-style. Path-style is deprecated.

### 5. Troubleshooting

`AccessDenied` on the public URL almost always means:

1. **BPA still blocks the policy.** The Permissions tab should show "Public" once both BPA and the policy are correct.
2. **The bucket policy has no `/*`** on the resource ARN, or the bucket name is wrong.
3. **The object does not exist.** Do a check with `aws s3 ls s3://<bucket>/<prefix>/`. When `s3:ListBucket` is not granted, AWS returns `AccessDenied` instead of `NoSuchKey`. This hides objects that do not exist.

## Cloudflare R2

R2 is S3-compatible with a few quirks.

### 1. Create the bucket

In the Cloudflare dashboard, select **R2** → **Create bucket**. R2 names are scoped to your account, not globally unique.

### 2. Make it public via a custom subdomain

R2 does not expose a public `*.r2.cloudflarestorage.com` URL. That endpoint is API-only and requires signed requests. Public access requires a **custom subdomain** under a Cloudflare-managed zone:

In the bucket, select **Settings** → **Public access** → **Custom Domains** → **Connect Domain**. Enter the subdomain, for example `repositories-test.omnipackage.org`. Cloudflare provisions DNS and TLS automatically.

The `r2.dev` subdomain is rate-limited and meant for development. Do not use it for a real repository.

### 3. Create R2 API credentials

In the R2 dashboard, select **Manage R2 API Tokens** → **Create API token**. Set the permissions to **Object Read & Write**, scoped to the bucket. Cloudflare returns an Access Key ID, a Secret Access Key, and the S3 API endpoint (`https://<account-id>.r2.cloudflarestorage.com`).

### 4. Repository configuration

```yaml
- name: test repo on Cloudflare R2
  provider: s3
  gpg_private_key_base64: "${GPG_PRIVATE_KEY_BASE64}"
  package_name: "sample-project"
  s3:
    bucket: repositories-test
    path_in_bucket: "sample-project"
    bucket_public_url: "https://repositories-test.omnipackage.org"
    endpoint: "${CLOUDFLARE_R2_ENDPOINT}"
    access_key_id: "${CLOUDFLARE_R2_ACCESS_KEY_ID}"
    secret_access_key: "${CLOUDFLARE_R2_SECRET_ACCESS_KEY}"
    region: auto
    force_path_style: true
    # Optional — see "CDN cache purge" below
    cloudflare_zone_id: "${CLOUDFLARE_ZONE_ID}"
    cloudflare_api_token: "${CLOUDFLARE_API_TOKEN}"
```

Field notes:

- `bucket_public_url`: your custom subdomain. It must be the public host, **not** the R2 API endpoint.
- `endpoint`: the S3 API endpoint of R2, scoped to the account. OmniPackage uses it only for uploads.
- `region: auto`: R2 ignores the region. SigV4 still needs *some* value, and `auto` is what Cloudflare documents.
- `force_path_style: true`: this value is required. R2's endpoint is account-scoped, so the bucket goes in the path.

### 5. CDN cache purge (optional)

Custom-subdomain R2 traffic flows through Cloudflare's edge, which caches `GET` responses. Without a purge, the edge can serve stale repository metadata (`Release`, `Packages.gz`, `repodata/`, the pacman `.db.tar.gz`) until the TTL expires.

If both `cloudflare_zone_id` and `cloudflare_api_token` are set, OmniPackage purges the affected URL prefix after each upload. OmniPackage treats them as a pair. If one of them is not set, OmniPackage skips the purge step silently. A purge failure logs a warning but does not fail the publish.

To get them:

- **Zone ID**: in the Cloudflare dashboard, go to your domain → **Overview** sidebar (right side).
- **API token**: select **My Profile** → **API Tokens** → **Create Token**. Create a custom token with **Zone → Cache Purge → Purge**, scoped to the zone. Do not use the global API key.

If you can tolerate the edge TTL on repository updates, skip this step.

## Google Cloud Storage

GCS speaks an S3-compatible API.

### 1. Create the bucket

In the console, select **Cloud Storage** → **Buckets** → **+ Create**. Names are globally unique. Set **Access control = Uniform bucket-level access**.

### 2. Service account + HMAC keys

GCS authenticates the S3 API with **HMAC keys**, not JSON service-account files. Bind the key to a dedicated service account so that you can rotate it independently.

1. In **IAM & Admin** → **Service Accounts**, create `omnipackage-publisher`.
2. In the bucket, select **Permissions** → **Grant access**. Set the principal to the service account email. Set the role to **Storage Object Admin**.
3. Select **Cloud Storage** → **Settings** → **Interoperability** → **+ Create a key for a service account**. Pick the publisher service account.
4. Copy the access key and secret into your env file as `GCS_HMAC_ACCESS_KEY_ID` and `GCS_HMAC_SECRET_ACCESS_KEY`.

### 3. Make objects publicly readable

- Set **Public access prevention** (Configuration tab) to **Off**.
- In **Permissions** → **Grant access**, add the principal `allUsers` with the role **Storage Object Viewer**.

The bucket header then shows a "Public to internet" badge.

### 4. Repository configuration

```yaml
- name: GCS europe-southwest1
  provider: s3
  gpg_private_key_base64: "${GPG_PRIVATE_KEY_BASE64}"
  package_name: "sample-project"
  s3:
    bucket: omnipackage-repos
    path_in_bucket: "sample-project"
    bucket_public_url: "https://storage.googleapis.com/omnipackage-repos"
    endpoint: "https://storage.googleapis.com"
    access_key_id: "${GCS_HMAC_ACCESS_KEY_ID}"
    secret_access_key: "${GCS_HMAC_SECRET_ACCESS_KEY}"
    region: europe-southwest1
    force_path_style: true
```

Field notes:

- `bucket_public_url`: the path-style URL. Do not use the virtual-hosted URL (`<bucket>.storage.googleapis.com`).
- `endpoint`: the single global endpoint. GCS has no regional variant.
- `region`: the value must match the bucket's actual location. SigV4 is region-bound. Do not use `auto`.
- `force_path_style: true`: this value is required. Virtual-hosted style trips signature mismatches.

### 5. Cache and custom domains

GCS serves public objects with `Cache-Control: public, max-age=3600` by default, so republished repository metadata can be stale for up to an hour. If that matters, override the bucket-default `Cache-Control` or set per-object headers.

GCS cannot serve a custom domain over HTTPS on its own. Put a Google HTTPS Load Balancer with a backend bucket in front of it, or put Cloudflare in front of it. With Cloudflare, use the `cloudflare_zone_id` and `cloudflare_api_token` fields for cache purges, as in the R2 setup.
