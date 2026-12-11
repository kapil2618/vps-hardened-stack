#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
cd "${PROJECT_DIR}"

if [ ! -f "${PROJECT_DIR}/.env" ]; then
  echo "ERROR: .env file not found in ${PROJECT_DIR}" >&2
  exit 1
fi

set -a
source "${PROJECT_DIR}/.env"
set +a

command -v restic >/dev/null 2>&1 || {
  echo "ERROR: restic is not installed." >&2
  exit 1
}

# Normalize local relative repo paths so cron jobs work from any directory
if [[ "${RESTIC_REPOSITORY}" == ./* ]]; then
  export RESTIC_REPOSITORY="${PROJECT_DIR}/${RESTIC_REPOSITORY#./}"
fi

STAGING_DIR="${PROJECT_DIR}/backups/.staging"
cleanup() {
  rm -rf "${STAGING_DIR}"
}
trap cleanup EXIT

mkdir -p "${STAGING_DIR}"
chmod 700 "${STAGING_DIR}"

# Initialize local directory if using a filesystem repo
if [[ "${RESTIC_REPOSITORY}" == /* ]]; then
  mkdir -p "${RESTIC_REPOSITORY}"
fi

if ! restic cat config >/dev/null 2>&1; then
  echo "[1/5] Initializing new Restic repository at ${RESTIC_REPOSITORY}..."
  restic init
else
  echo "[1/5] Restic repository verified."
fi

echo "[2/5] Dumping PostgreSQL database (${POSTGRES_DB})..."
docker compose exec -T postgres pg_dump \
  -U "${POSTGRES_USER}" \
  -d "${POSTGRES_DB}" \
  --format=custom \
  --no-owner \
  --no-acl \
  > "${STAGING_DIR}/postgres.dump"

if [ ! -s "${STAGING_DIR}/postgres.dump" ]; then
  echo "ERROR: PostgreSQL dump is empty." >&2
  exit 1
fi

echo "[3/5] Archiving n8n data directory..."
docker compose exec -T n8n tar -czf - -C /home/node .n8n \
  > "${STAGING_DIR}/n8n_data.tar.gz"

echo "[4/5] Encrypting and pushing snapshot to Restic..."
restic backup "${STAGING_DIR}" --tag vps-stack

echo "[5/5] Pruning old snapshots (7 daily, 4 weekly, 12 monthly)..."
restic forget \
  --tag vps-stack \
  --keep-daily 7 \
  --keep-weekly 4 \
  --keep-monthly 12 \
  --prune

echo "BACKUP COMPLETE: $(date -u '+%Y-%m-%d %H:%M:%S UTC')"