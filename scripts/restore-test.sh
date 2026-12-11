#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
cd "${PROJECT_DIR}"

set -a
source "${PROJECT_DIR}/.env"
set +a

command -v restic >/dev/null 2>&1 || {
  echo "ERROR: restic is not installed." >&2
  exit 1
}

if [[ "${RESTIC_REPOSITORY}" == ./* ]]; then
  export RESTIC_REPOSITORY="${PROJECT_DIR}/${RESTIC_REPOSITORY#./}"
fi

RESTORE_DIR="$(mktemp -d)"
TEST_DB="restore_test_$(date +%Y%m%d_%H%M%S)"

cleanup() {
  rm -rf "${RESTORE_DIR}"
  docker compose exec -T postgres dropdb --if-exists -U "${POSTGRES_USER}" "${TEST_DB}" >/dev/null 2>&1 || true
}
trap cleanup EXIT

echo "[1/5] Checking repository integrity..."
restic check >/dev/null

SNAPSHOT_ID="$(restic snapshots --tag vps-stack --latest 1 --compact | awk '/^[0-9a-f]{8} / {print $1}' | tail -n 1 || true)"
echo "[2/5] Restoring latest snapshot (${SNAPSHOT_ID:-latest}) to temporary folder..."
restic restore latest --tag vps-stack --target "${RESTORE_DIR}" >/dev/null

DUMP_FILE="$(find "${RESTORE_DIR}" -type f -name "postgres.dump" | head -n 1)"
N8N_ARCHIVE="$(find "${RESTORE_DIR}" -type f -name "n8n_data.tar.gz" | head -n 1)"

if [ -z "${DUMP_FILE}" ] || [ ! -s "${DUMP_FILE}" ]; then
  echo "ERROR: postgres.dump missing or empty in restored snapshot." >&2
  exit 1
fi

if [ -z "${N8N_ARCHIVE}" ] || ! tar -tzf "${N8N_ARCHIVE}" >/dev/null 2>&1; then
  echo "ERROR: n8n_data.tar.gz missing or corrupted in restored snapshot." >&2
  exit 1
fi

echo "[3/5] Creating isolated test database (${TEST_DB})..."
docker compose exec -T postgres createdb -U "${POSTGRES_USER}" "${TEST_DB}"

echo "[4/5] Running pg_restore into ${TEST_DB}..."
docker compose exec -T postgres pg_restore \
  -U "${POSTGRES_USER}" \
  -d "${TEST_DB}" \
  --no-owner \
  --no-acl \
  --exit-on-error \
  < "${DUMP_FILE}"

echo "[5/5] Verifying restored tables..."
TABLE_COUNT="$(docker compose exec -T postgres psql -U "${POSTGRES_USER}" -d "${TEST_DB}" -tAc \
  "SELECT count(*) FROM information_schema.tables WHERE table_schema = 'public';" | tr -d '[:space:]')"

if [ -z "${TABLE_COUNT}" ] || [ "${TABLE_COUNT}" -le 0 ]; then
  echo "ERROR: Restore succeeded but found 0 tables in ${TEST_DB}." >&2
  exit 1
fi

WORKFLOW_COUNT="$(docker compose exec -T postgres psql -U "${POSTGRES_USER}" -d "${TEST_DB}" -tAc \
  "SELECT count(*) FROM workflow_entity;" 2>/dev/null | tr -d '[:space:]' || echo "0")"

echo "----------------------------------------"
echo "RESTORE TEST PASSED"
echo "Snapshot ID     : ${SNAPSHOT_ID:-latest}"
echo "Tables Restored : ${TABLE_COUNT}"
echo "n8n Workflows   : ${WORKFLOW_COUNT}"
echo "n8n Archive     : Valid gzip tar"
echo "Verified At     : $(date -u '+%Y-%m-%d %H:%M:%S UTC')"
echo "----------------------------------------"