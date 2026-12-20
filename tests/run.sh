#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

if [[ -n "${TEST_IMAGE:-}" ]]; then
  IMAGE="${TEST_IMAGE}"
  BUILD=false
else
  IMAGE="${IMAGE:-superset-gristapi:test}"
  BUILD=true
fi

for arg in "$@"; do
  case "${arg}" in
    --no-build)
      BUILD=false
      ;;
    -h|--help)
      printf 'Usage: %s [--no-build]\n' "$0"
      printf '  TEST_IMAGE=<tag>  Pre-built Docker image tag to test (implies --no-build)\n'
      printf '  IMAGE=<tag>       Docker image tag to build/test (default: superset-gristapi:test)\n'
      exit 0
      ;;
    *)
      printf 'Unknown argument: %s\n' "${arg}" >&2
      exit 2
      ;;
  esac
done

PASSED=0
FAILED=0

pass() {
  PASSED=$((PASSED + 1))
  printf '  PASS: %s\n' "$1"
}

fail() {
  FAILED=$((FAILED + 1))
  printf '  FAIL: %s\n' "$1" >&2
  if [[ -n "${2:-}" ]]; then
    printf '        %s\n' "$2" >&2
  fi
}

assert_eq() {
  local name="$1" actual="$2" expected="$3"
  if [[ "${actual}" == "${expected}" ]]; then
    pass "${name}"
  else
    fail "${name}" "expected=$(printf '%q' "${expected}") actual=$(printf '%q' "${actual}")"
  fi
}

assert_contains() {
  local name="$1" haystack="$2" needle="$3"
  if [[ "${haystack}" == *"${needle}"* ]]; then
    pass "${name}"
  else
    fail "${name}" "expected output to contain $(printf '%q' "${needle}")"
  fi
}

if [[ "${BUILD}" == "true" ]]; then
  printf 'Building test image %s...\n' "${IMAGE}"
  commit_hash="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo 'unknown')"
  build_date="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  docker build \
    --build-arg COMMIT_REF=test \
    --build-arg COMMIT_HASH="${commit_hash}" \
    --build-arg BUILD_DATE="${build_date}" \
    -t "${IMAGE}" \
    "${REPO_ROOT}"
fi

printf 'Running container tests against %s...\n' "${IMAGE}"

# 1. OCI labels
assert_eq "OCI label title" \
  "$(docker inspect --format '{{index .Config.Labels "org.opencontainers.image.title"}}' "${IMAGE}")" \
  "Docker Superset GristAPI"
assert_eq "OCI label vendor" \
  "$(docker inspect --format '{{index .Config.Labels "org.opencontainers.image.vendor"}}' "${IMAGE}")" \
  "PSA Intelligence"
assert_eq "OCI label licenses" \
  "$(docker inspect --format '{{index .Config.Labels "org.opencontainers.image.licenses"}}' "${IMAGE}")" \
  "Apache-2.0"
assert_eq "OCI label source" \
  "$(docker inspect --format '{{index .Config.Labels "org.opencontainers.image.source"}}' "${IMAGE}")" \
  "https://github.com/psaintelligence/docker-superset-gristapi"

# 2. Non-root runtime user
user_name="$(docker run --rm --entrypoint whoami "${IMAGE}")"
assert_eq "container runs as non-root user superset" "${user_name}" "superset"

# 3. Shillelagh + GristAPI adapter import and registration
adapter_check="$(docker run --rm --entrypoint python "${IMAGE}" -c \
  'import shillelagh, shillelagh_gristapi; from shillelagh.adapters.registry import registry; adapters = sorted(registry.load_all().keys()); print("OK", "gristapi" in adapters, adapters)')"
assert_contains "shillelagh and shillelagh_gristapi import cleanly" "${adapter_check}" "OK True"

# 4. Superset CLI available (Click/Flask CLI outputs Flask version cleanly without DB init)
superset_ver="$(docker run --rm --entrypoint superset "${IMAGE}" --version 2>&1)"
assert_contains "superset CLI responds to --version" "${superset_ver,,}" "flask"

# 5. Inherited HEALTHCHECK metadata is present
hc="$(docker inspect --format '{{if .Config.Healthcheck}}{{.Config.Healthcheck.Test}}{{else}}none{{end}}' "${IMAGE}")"
if [[ "${hc}" != "none" ]]; then
  pass "HEALTHCHECK is configured"
else
  fail "HEALTHCHECK is configured" "expected Healthcheck to be set"
fi

printf '\nContainer tests: %d passed, %d failed\n' "${PASSED}" "${FAILED}"
[[ "${FAILED}" -eq 0 ]]
