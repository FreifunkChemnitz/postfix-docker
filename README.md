# postfix-docker

Minimal [Postfix](https://www.postfix.org/) container image for Freifunk Chemnitz.
Alpine packages, no mail configuration baked in: the deployment mounts its own
`main.cf`, `master.cf` and lookup tables. Used by the `ffc-mash` role
`ffc_postfix` (mail migration on newton, FreifunkChemnitz/ffc-mash#152).

```
docker pull ghcr.io/freifunkchemnitz/postfix-docker:3.11
```

## Contents

- Alpine `3.24.x` with `postfix`, `postfix-mysql`, `postfix-pcre`, `ca-certificates`, `tzdata`
- Map types: `mysql`, `pcre`, `lmdb` (default), `texthash`, `inline`, `regexp`, `cidr`, … (`postconf -m`)
- No SASL server: authenticate via Dovecot (`smtpd_sasl_type = dovecot`, TCP to the Dovecot container)
- No DKIM: sign via a milter (e.g. Rspamd)

## Tags

| Tag | Meaning |
|---|---|
| `3.11.8` | exact Postfix version, rebuilt weekly with Alpine fixes |
| `3.11` | latest patch release of the series |
| `3.11.8-alpine3.24.4` | exact Postfix and Alpine version |
| `latest` | latest build from `main` |
| `sha-<commit>` | build of a specific commit |

The Postfix series is set by `POSTFIX_SERIES` in the `Dockerfile`; a build fails if Alpine
does not ship that series. The weekly scheduled build picks up patch releases; Dependabot
bumps the Alpine base image and the GitHub Actions.

## Usage

```
docker run -d --name postfix \
  -p 25:25 -p 465:465 -p 587:587 \
  -v ./main.cf:/etc/postfix/main.cf:ro \
  -v ./master.cf:/etc/postfix/master.cf:ro \
  -v ./sql:/etc/postfix/sql:ro \
  -v ./tls:/etc/postfix/tls:ro \
  -v postfix-spool:/var/spool/postfix \
  ghcr.io/freifunkchemnitz/postfix-docker:3.11
```

- **Logging**: set `maillog_file = /dev/stdout` in a mounted `main.cf` to get logs via `docker logs`
  (the stock config in the image already does).
- **Mount single files or subdirectories, not all of `/etc/postfix`**: the image's
  `dynamicmaps.cf` and `dynamicmaps.cf.d/` register the `mysql` and `pcre` modules.
  Mounted files should be owned by root.
- **Lookup tables**: prefer `texthash:` for small static maps; `lmdb:`/`hash:` files need `postmap`
  (e.g. in a start hook).
- **Queue**: keep `/var/spool/postfix` on a volume so queued mail survives restarts.
- **Start hooks**: `*.sh` files in `/docker-entrypoint.d/` run before Postfix starts.
  The entrypoint then removes a stale PID file, runs `postfix set-permissions` and `postfix check`.
- **Reload** after config or certificate changes: `docker exec postfix postfix reload`.
- **Health**: the healthcheck tests that the master process is alive.

## Build

```
docker build -t postfix-docker .
```

CI (`.github/workflows/docker-publish.yml`) builds and smoke-tests every PR, and on `main`,
weekly and on manual dispatch pushes `linux/amd64` and `linux/arm64` images to GHCR.
