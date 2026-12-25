#!/bin/sh
# Restore a backup into this checkout. Run from the repository root on the machine being restored:
#   scripts/restore.sh /path/to/backups [dump-file]
# Uses the newest dump unless one is named. The database must be empty (a fresh `data/` folder).
set -eu
SRC=${1:?usage: scripts/restore.sh <backup folder> [dump file]}
DUMP=${2:-$(ls -1 "$SRC"/db/sfl-*.sql.gz | sort | tail -1)}
echo "Restoring database from $DUMP"
docker compose up -d db
until docker compose exec -T db pg_isready -U sfl -d sfl >/dev/null 2>&1; do sleep 1; done
gunzip -c "$DUMP" | docker compose exec -T db psql -q -U sfl -d sfl -v ON_ERROR_STOP=1 >/dev/null
echo "Restoring media files"
mkdir -p "${DATA_DIR:-./data}/media"
cp -R "$SRC"/media/. "${DATA_DIR:-./data}/media/"
docker compose up -d
echo "Done. Check: curl localhost:${API_PORT:-8000}/health"
