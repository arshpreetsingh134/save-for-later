#!/bin/sh
# Runs inside the `backup` service: a compressed database dump plus a mirror of the media files.
# `backup.sh once` makes one backup and exits; with no argument it makes one every night at 03:00.
set -eu
DEST=/backups
KEEP=${BACKUP_KEEP_DAYS:-14}

run_backup() {
  mkdir -p "$DEST/db" "$DEST/media"
  stamp=$(date +%Y%m%d-%H%M%S)
  pg_dump "$DATABASE_URL" | gzip > "$DEST/db/.partial.sql.gz"
  mv "$DEST/db/.partial.sql.gz" "$DEST/db/sfl-$stamp.sql.gz"
  cp -au /data/media/. "$DEST/media/"
  find "$DEST/db" -name 'sfl-*.sql.gz' -mtime +"$KEEP" -delete
  echo "[backup] $(date) wrote db/sfl-$stamp.sql.gz ($(du -sh "$DEST/db/sfl-$stamp.sql.gz" | cut -f1)), media mirrored"
}

if [ "${1:-}" = "once" ]; then run_backup; exit 0; fi
while true; do
  now=$(date +%s); target=$(date -d "today 03:00" +%s)
  [ "$target" -le "$now" ] && target=$(date -d "tomorrow 03:00" +%s)
  sleep $((target - now))
  run_backup || echo "[backup] FAILED $(date)"
done
