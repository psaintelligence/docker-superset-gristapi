# Docker Superset GristAPI

[![Container Build & Publish](https://github.com/psaintelligence/docker-superset-gristapi/actions/workflows/docker-publish.yml/badge.svg)](https://github.com/psaintelligence/docker-superset-gristapi/actions/workflows/docker-publish.yml)
[![License: Apache-2.0](https://img.shields.io/badge/License-Apache--2.0-blue.svg)](https://github.com/psaintelligence/docker-superset-gristapi/blob/main/LICENSE)

Maintained by **[PSA Intelligence](https://github.com/psaintelligence)**.

A Docker image extending [**Apache Superset**](https://github.com/apache/superset) with [**shillelagh-gristapi**](https://github.com/qleroy/shillelagh-gristapi) (using the [**Shillelagh**](https://github.com/betodealmeida/shillelagh) version already bundled with Superset) so Superset can query [**Grist**](https://github.com/gristlabs/grist-core) documents over the Grist REST API as SQL tables.

## Features

- **Unmodified Apache Superset** — extends the digest-pinned `apache/superset` image and preserves its non-root `superset` user, CLI commands, and upstream entrypoint.
- **Uses Superset's bundled `shillelagh`** — does not pin or reinstall `shillelagh` separately, avoiding version drift and redundant uninstall/reinstall cycles with upstream Superset.
- **Grist API adapter (`shillelagh-gristapi`)** — adds only the Grist REST API adapter so Superset can run SQL queries directly against Grist documents.
- **Automated dependency tracking** — base image digest and `requirements.txt` Python pin (`shillelagh-gristapi`) are tracked via Dependabot.

## Quick Start

**GitHub Container Registry (Primary):** `ghcr.io/psaintelligence/superset-gristapi:latest`
**Docker Hub (Secondary Mirror):** `psaintelligence/superset-gristapi:latest`

| Registry | Package Page | Pull Command |
| --- | --- | --- |
| **GitHub Container Registry (Primary)** | https://github.com/psaintelligence/docker-superset-gristapi/pkgs/container/superset-gristapi | `docker pull ghcr.io/psaintelligence/superset-gristapi:latest` |
| **Docker Hub (Secondary)** | https://hub.docker.com/r/psaintelligence/superset-gristapi | `docker pull psaintelligence/superset-gristapi:latest` |

> **`SUPERSET_SECRET_KEY` is required.** Generate a strong stable key once (`openssl rand -base64 42`) and store it in your secret manager — Superset refuses to start with the default key.

```bash
docker run -d \
  --name superset \
  -p 8088:8088 \
  -e "SUPERSET_SECRET_KEY=$(openssl rand -base64 42)" \
  --restart unless-stopped \
  ghcr.io/psaintelligence/superset-gristapi:latest
```

### Initialize the Metadata Database

Run the standard Superset bootstrap once against a fresh container:

```bash
docker exec -it superset superset db upgrade
docker exec -it superset superset fab create-admin \
  --username admin \
  --firstname Superset \
  --lastname Admin \
  --email admin@superset.io \
  --password admin
docker exec -it superset superset init
```

Then open <http://localhost:8088/login/> and change the initial password.

### Docker Compose

See [`examples/docker-compose.yml`](examples/docker-compose.yml):

```yaml
services:
  superset:
    image: ghcr.io/psaintelligence/superset-gristapi:latest
    ports:
      - "8088:8088"
    environment:
      SUPERSET_SECRET_KEY: "${SUPERSET_SECRET_KEY:?generate with openssl rand -base64 42}"
    volumes:
      - superset_home:/app/superset_home
    restart: unless-stopped

volumes:
  superset_home:
```

## Configuration

| Setting | Default | Description |
| --- | --- | --- |
| Port | `8088` | Apache Superset web UI port |
| Runtime User | `superset` | Non-root user inherited from `apache/superset` |
| `SUPERSET_SECRET_KEY` | *(required)* | Session & encrypted column secret key |
| `SQLALCHEMY_DATABASE_URI` | SQLite in `/app/superset_home` | Point at PostgreSQL for production deployments |

### Connecting to Grist

In Superset, add a new database connection using the safe Shillelagh SQLAlchemy URI:

```text
shillelagh+safe://
```

Configure the Grist adapter parameters (server URL and API key) in the database connection's **Advanced → Engine Parameters**, then query Grist resources as virtual tables in SQL Lab:

- `SELECT * FROM "grist://"` — list documents
- `SELECT * FROM "grist://<doc_id>"` — list tables in a document
- `SELECT * FROM "grist://<doc_id>/<table_id>"` — query rows from a table

## Security & Verification

All `v*` release images are scanned with Trivy, signed with keyless Sigstore Cosign (GitHub Actions OIDC), and published with GitHub Artifact Attestations (SLSA provenance and CycloneDX SBOM) on GHCR.

> **Trivy gate override:** `trivy_block_severity` is currently set to `""` in [`.github/workflows/docker-publish.yml`](.github/workflows/docker-publish.yml) because upstream `apache/superset:6.1.0`'s Python virtualenv ships `CRITICAL` CVEs (the Debian OS layer and `shillelagh-gristapi==0.2.1` have zero findings). Trivy JSON and SARIF reports are still generated and uploaded on every workflow run.

```bash
# Verify GitHub SLSA build provenance (GHCR)
gh attestation verify oci://ghcr.io/psaintelligence/superset-gristapi:latest \
  --owner psaintelligence

# Verify GitHub CycloneDX SBOM attestation (GHCR)
gh attestation verify oci://ghcr.io/psaintelligence/superset-gristapi:latest \
  --owner psaintelligence \
  --predicate-type https://cyclonedx.org/bom

# Verify Sigstore Cosign keyless signature (GHCR or Docker Hub)
cosign verify ghcr.io/psaintelligence/superset-gristapi:latest \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  --certificate-identity-regexp '^https://github\.com/psaintelligence/github-workflows-public/\.github/workflows/container-publish\.yml@'
```

## Building from Source & Local Testing

Only `shillelagh-gristapi` is pinned in [`requirements.txt`](requirements.txt) — `shillelagh` itself is inherited directly from the digest-pinned `apache/superset` base image in [`Dockerfile`](Dockerfile).

| Build `ARG` | Default | Description |
| --- | --- | --- |
| `COMMIT_REF` | `unknown` | OCI `org.opencontainers.image.version` label |
| `COMMIT_HASH` | `unknown` | OCI `org.opencontainers.image.revision` label |
| `BUILD_DATE` | `unknown` | OCI `org.opencontainers.image.created` label |

```bash
make build  # Build local image with Git/date OCI labels
make lint   # Run Hadolint, ShellCheck, compose, and README checks
make test   # Run container smoke tests (./tests/run.sh)
make scan   # Run Trivy vulnerability scan (HIGH,CRITICAL)
make check  # Run lint, test, and scan
```

Or run directly:

```bash
docker build -t ghcr.io/psaintelligence/superset-gristapi:local .

# Run container smoke tests
./tests/run.sh
```

## Credits & License

- **Apache Superset** — [`apache/superset`](https://github.com/apache/superset)
- **Shillelagh** — [`betodealmeida/shillelagh`](https://github.com/betodealmeida/shillelagh)
- **Grist API adapter** — [`qleroy/shillelagh-gristapi`](https://github.com/qleroy/shillelagh-gristapi)
- **License** — Apache License 2.0 — see [LICENSE](LICENSE).
