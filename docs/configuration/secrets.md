---
description: "`secrets` reference: pass values like GPG keys and S3 credentials into the build, but keep them out of config.yml."
---

# `secrets`

`secrets:` is a top-level map of name-to-value pairs that need to reach the build but must not appear in `config.yml`. Values typically come from `${...}` substitution so the literal value stays in `.env` or the process environment.

```yaml
secrets:
  API_TOKEN: ${API_TOKEN}
  SENTRY_DSN: ${SENTRY_DSN}
```

A typical case is a build-time identifier baked into the application, like Sentry's `SENTRY_DSN`. A leak is not catastrophic, but the value should not be in version control. The build must embed it into the binary or into a configuration file that the package ships.

## Where secrets are visible

Each entry in `secrets:` reaches the build through three independent paths.

**1. Environment variables inside the build container.** OmniPackage passes every entry to the container as `-e NAME=value`. Everything that runs inside the container sees the entries as ordinary environment variables (`$API_TOKEN`, `$SENTRY_DSN`). This includes `before_build_script`, the spec `%build` and `%install` scriptlets, and `debian/rules` recipes. It also includes all programs that these scripts run.

**2. The Liquid template context.** OmniPackage also exposes the secrets as a `secrets` object in the template scope:

{% raw %}
```liquid
%post
echo "SENTRY_DSN={{ secrets.SENTRY_DSN }}" >> /etc/my-app/sentry.env
```
{% endraw %}

Substitution happens at render time. OmniPackage writes the rendered spec or control file to disk in the build directory, with the literal value in it. That is fine for ephemeral CI runners. **Do not** template secrets into files that ship inside the package. Anyone who downloads the package can read them.

**3. As `${...}` substitution targets in `config.yml`.** Secrets use the same `${}` expansion as all other values from the environment. After `config.yml` references a secret, it is a plain string in the parsed configuration. The `secrets:` block is what makes it cross into the container in step 1.

## Log redaction

OmniPackage gives every value in `secrets:` to the logger as a redaction term. Everything that OmniPackage prints goes through a substring replace that changes each secret value to `[REDACTED]`. This includes its own progress lines and the stdout and stderr that it captures from the container. If a build script accidentally `echo`s `$API_TOKEN`, the captured line shows up as `[REDACTED]`.

Two caveats:

- **Redaction is a plain substring replace, not a regex or whole-token match.** Short or non-unique secret values can match unrelated text in the log. Use long, unique values.
- **Redaction only applies to OmniPackage's own log output.** Files written *into* the build keep the literal value, for example a rendered spec that contains {% raw %}`{{ secrets.X }}`{% endraw %}. That is what makes them work. Treat the build directory the same way as the GPG key on disk.

## What gets logged at startup

The job variables line at the top of each build shows only the **keys** of the `secrets:` map, never the values:

```
starting build for fedora_42, variables: version=1.2.3 current_time_rfc2822=... secrets=[API_TOKEN, SENTRY_DSN]
```

Use this line to make sure that OmniPackage loaded the correct secrets. The line does not leak their values into CI logs.
