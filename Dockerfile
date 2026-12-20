# syntax=docker/dockerfile:1

# https://github.com/apache/superset
# https://hub.docker.com/r/apache/superset/tags
FROM docker.io/apache/superset:6.1.0@sha256:16b50bbef6648912a79e3293d418fefa743ce555d36c5af6b85d859119ed7f88

USER root

COPY requirements.txt /tmp/requirements.txt

# hadolint ignore=DL3008,DL3013
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    rm -f /etc/apt/apt.conf.d/docker-clean && \
    export DEBIAN_FRONTEND=noninteractive && \
    apt-get update && \
    apt-get upgrade -y --no-install-recommends && \
    uv pip install --no-cache pip && \
    uv pip install --no-cache -r /tmp/requirements.txt && \
    rm -f /tmp/requirements.txt && \
    apt-get autoremove -y && \
    rm -rf /var/lib/apt/lists/* /var/cache/apt/archives/*

# Upstream apache/superset defines the non-root "superset" user
# hadolint ignore=DL3066
USER superset

# Build metadata for OCI labels (placed late to preserve layer cache)
ARG COMMIT_REF="unknown"
ARG COMMIT_HASH="unknown"
ARG BUILD_DATE="unknown"

LABEL org.opencontainers.image.title="Docker Superset Shillelagh GristAPI" \
      org.opencontainers.image.description="Apache Superset extended with Shillelagh and shillelagh-gristapi to query Grist documents as SQL tables" \
      org.opencontainers.image.authors="Nicholas de Jong <ndejong@psaintelligence.ai>" \
      org.opencontainers.image.vendor="PSA Intelligence" \
      org.opencontainers.image.source="https://github.com/psaintelligence/docker-superset-shillelagh-gristapi" \
      org.opencontainers.image.url="https://github.com/psaintelligence/docker-superset-shillelagh-gristapi" \
      org.opencontainers.image.documentation="https://github.com/psaintelligence/docker-superset-shillelagh-gristapi#readme" \
      org.opencontainers.image.licenses="Apache-2.0" \
      org.opencontainers.image.version="${COMMIT_REF}" \
      org.opencontainers.image.revision="${COMMIT_HASH}" \
      org.opencontainers.image.created="${BUILD_DATE}"
