# docker-superset-shillelagh-gristapi

A Docker image based on [**Apache Superset**](https://github.com/apache/superset)
that bundles [**Shillelagh**](https://github.com/betodealmeida/shillelagh) and the
[**shillelagh-gristapi**](https://github.com/qleroy/shillelagh-gristapi) adapter,
so Superset can query [**Grist**](https://github.com/gristlabs/grist-core) documents
over the Grist REST API as if they were SQL tables.

Maintained by **[PSA Intelligence](https://github.com/psaintelligence)**.

## Features

This image extends the official `apache/superset` image without forking it - it
installs two Python packages on top and otherwise leaves the upstream entrypoint,
configuration, and behavior intact.

- **Superset, unmodified** - built directly from `apache/superset` (default
  `6.1.0`); all upstream features, CLI commands, and config options work as-is.
- **Shillelagh `[all]`** - bundled at version `1.4.3`, providing the DBAPI 2.0
  interface and SQLAlchemy dialect that lets Superset treat external data sources
  (APIs, CSVs, Google Sheets, ...) as queryable tables.
- **Grist API adapter** - bundled at version `0.2.1`, registering a Grest API
  backend with Shillelagh so Superset can run SQL against Grist documents.
- **Pinned upstream versions** - each image tag is built from specific pinned
  versions of `apache/superset`, `shillelagh`, and `shillelagh-gristapi` for
  reproducibility. See the build arguments below.

## Quick start

Images are published to both Docker Hub and the GitHub Container Registry (GHCR).
Pick whichever registry you prefer - the image content is identical.

> **SECRET_KEY is required.** Superset refuses to start with the default
> `SECRET_KEY` and will crash-loop with `Refusing to start due to insecure
> SECRET_KEY`. Generate a strong random value and pass it via the
> `SUPERSET_SECRET_KEY` environment variable - see
> [Configuring Superset](https://superset.apache.org/docs/configuration/configuring-superset#specifying-a-secret_key).
>
> ```bash
> openssl rand -base64 42
> ```

```bash
# Docker Hub
docker pull psaintelligence/superset-shillelagh-gristapi:latest

# GHCR
docker pull ghcr.io/psaintelligence/superset-shillelagh-gristapi:latest

# Run on http://localhost:8088/
docker run -d \
  --name superset \
  -p 8088:8088 \
  -e SUPERSET_SECRET_KEY=$(openssl rand -base64 42) \
  --restart unless-stopped \
  psaintelligence/superset-shillelagh-gristapi:latest
```

Open <http://localhost:8088/> in your browser once the bootstrap below completes.
See the [Superset installation docs](https://superset.apache.org/docs/installation/installing-superset-from-scratch/)
for full setup details.

> For anything beyond a throwaway test, pass a stable `SUPERSET_SECRET_KEY`
> (generated once, stored in a secret manager) rather than regenerating it on
> every `docker run`: session cookies and encrypted columns are tied to it, so
> changing the key logs everyone out and renders previously encrypted data
> unreadable.

### Initialize the metadata database

A freshly started container ships with an empty metadata DB. Until you run the
migrations, every page that touches the `logs` table (e.g. the welcome screen)
errors out with `sqlite3.OperationalError: no such table: logs`. Run the
standard Superset bootstrap commands against the running container once:

```bash
# 1. Apply DB migrations (creates the logs table and everything else)
docker exec -it superset superset db upgrade

# 2. Create an admin user (interactive prompt)
docker exec -it superset superset fab create-admin \
  --username admin \
  --firstname Superset \
  --lastname Admin \
  --email admin@superset.io \
  --password admin

# 3. Create default roles and permissions
docker exec -it superset superset init
```

After step 3, log in at <http://localhost:8088/login/> with `admin` / `admin`
and change the password.

### Docker Compose

```yaml
services:
  superset:
    image: ghcr.io/psaintelligence/superset-shillelagh-gristapi:latest  # or psaintelligence/superset-shillelagh-gristapi:latest
    ports:
      - "8088:8088"
    environment:
      # Generate once: openssl rand -base64 42
      SUPERSET_SECRET_KEY: ${SUPERSET_SECRET_KEY:?generate with: openssl rand -base64 42}
    restart: unless-stopped
```

```bash
docker compose up -d

# Bootstrap the metadata DB (see steps 1-3 above)
docker compose exec superset superset db upgrade
docker compose exec superset superset fab create-admin \
  --username admin --firstname Superset --lastname Admin \
  --email admin@superset.io --password admin
docker compose exec superset superset init
```

> The default metadata DB is a SQLite file inside the container's writable
> layer and is lost when the container is removed. For any non-throwaway
> deployment mount a persistent volume (e.g. `-v superset_home:/app/superset_home`)
> or point `SQLALCHEMY_DATABASE_URI` at an external Postgres - see the
> [Superset config docs](https://superset.apache.org/docs/configuration/configuring-superset).


## Container Repos
- Docker Hub - <https://hub.docker.com/r/psaintelligence/superset-shillelagh-gristapi>
- GHCR - <https://github.com/psaintelligence/docker-superset-shillelagh-gristapi/pkgs/container/superset-shillelagh-gristapi>

## Building from source

The `Dockerfile` extends `apache/superset` and installs `shillelagh[all]` and
`shillelagh-gristapi` via `uv pip`. All upstream versions are parameterized as
build arguments so they can be overridden at build time.

```bash
git clone https://github.com/psaintelligence/docker-superset-shillelagh-gristapi.git
cd docker-superset-shillelagh-gristapi

# Build with the default pinned versions
docker build -t superset-shillelagh-gristapi:local .

# Build against different upstream versions
docker build -t superset-shillelagh-gristapi:local \
  --build-arg apache_superset_tag=6.1.0 \
  --build-arg shillelagh_tag=1.4.3 \
  --build-arg shillelagh_gristapi_tag=0.2.1 .

docker run --rm -p 8088:8088 superset-shillelagh-gristapi:local
```

### Build arguments

| Argument                  | Default | Source                                                                                          |
| ------------------------- | ------- | ----------------------------------------------------------------------------------------------- |
| `apache_superset_tag`     | `6.1.0` | [`apache/superset` on Docker Hub](https://hub.docker.com/r/apache/superset/tags)               |
| `shillelagh_tag`          | `1.4.3` | [`shillelagh` on PyPI](https://pypi.org/project/shillelagh/#history)                            |
| `shillelagh_gristapi_tag` | `0.2.1` | [`shillelagh-gristapi` on PyPI](https://pypi.org/project/shillelagh-gristapi/#history)          |

See the [`Dockerfile`](./Dockerfile) for the full build definition.

## CI / security

Each push to `dev` publishes a `dev-<sha>` tagged image; each `v*` tag publishes
both the version tag and `latest`. Every build is scanned with Trivy
(`HIGH,CRITICAL`, `ignore-unfixed`), a SARIF report is uploaded to the GitHub
Security tab, and a CycloneDX SBOM is attached as a build artifact. `v*` tags are
gated on Trivy `CRITICAL` findings - a critical vulnerability blocks the publish.

## Credits

- **Upstream project** - [`apache/superset`](https://github.com/apache/superset)
- **Shillelagh** - [`betodealmeida/shillelagh`](https://github.com/betodealmeida/shillelagh)
- **Grist API adapter** - [`qleroy/shillelagh-gristapi`](https://github.com/qleroy/shillelagh-gristapi)

## License

Apache License 2.0 - see [`LICENSE`](./LICENSE).
