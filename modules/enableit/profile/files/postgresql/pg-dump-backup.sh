#!/bin/bash
# THIS FILE IS MANAGED BY LINUXAID. CHANGES WILL BE LOST.
#
# Dumps the globals and every database to $BACKUP_DIR. A dump only gets its
# final name once it has been checked, and old dumps are only deleted after a
# run where everything succeeded.
set -o nounset
set -o errexit
set -o pipefail

PATH=/usr/bin:/usr/sbin:/bin:/sbin
DATE=$(date +%y%m%d-%H%M)
HOSTNAME=$(hostname -s)

# shellcheck source=/dev/null
. /etc/obmondo/pgsql/backup.env

# Empty when the host has no node_exporter.
METRICS_FILE=${METRICS_FILE:-}
METRICS=''
FAILED=0

for tool in xz psql pg_dump pg_dumpall pg_restore; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "Failed to find $tool - failing backup!" >&2
    exit 1
  fi
done

# A failed database keeps the timestamp and size of its last good dump, so the
# age of the backup can be alerted on. Prints nothing if there never was one.
previous_metrics() {
  [ -r "$METRICS_FILE" ] || return 0
  grep -F "{database=\"$1\"}" "$METRICS_FILE" | grep -v '^linuxaid_db_backup_last_run_success' || true
}

add_metrics() {
  local label=$1 ok=$2 file=${3:-}
  # Escape as the prometheus text format wants it
  label=${label//\\/\\\\}
  label=${label//\"/\\\"}
  if [ "$ok" -eq 1 ]; then
    METRICS+="linuxaid_db_backup_last_success_timestamp_seconds{database=\"$label\"} $(date +%s)"$'\n'
    METRICS+="linuxaid_db_backup_last_size_bytes{database=\"$label\"} $(stat -c %s "$file")"$'\n'
  else
    local previous
    previous=$(previous_metrics "$label")
    [ -z "$previous" ] || METRICS+="$previous"$'\n'
  fi
  METRICS+="linuxaid_db_backup_last_run_success{database=\"$label\"} $ok"$'\n'
}

# This does not run as root and cannot create files in the textfile directory,
# so puppet creates the file and it is overwritten in place.
write_metrics() {
  [ -w "$METRICS_FILE" ] || return 0
  local sorted
  sorted=$(printf '%s' "$1" | LC_ALL=C sort)
  printf '%s\n' "$sorted" >"$METRICS_FILE"
}

# xz catches a truncated file, pg_restore one that is not a readable dump.
# pg_restore stops reading after the table of contents, which kills xz with
# SIGPIPE, so only the exit code of pg_restore counts.
verify() {
  local file=$1 format=$2
  xz -t "$file" || return 1
  [ "$format" = custom ] || return 0
  ( set +o pipefail; xz -dc "$file" 2>/dev/null | pg_restore --list >/dev/null )
}

# dump <name> <plain|custom> <command...>
dump() {
  local name=$1 format=$2 file
  shift 2
  file="$BACKUP_DIR/$HOSTNAME-$DATE-$name.sqlc.xz"
  if "$@" | xz >"$file.partial" && verify "$file.partial" "$format" && mv "$file.partial" "$file"; then
    add_metrics "$name" 1 "$file"
  else
    echo "Backup of $name failed!" >&2
    rm -f "$file.partial"
    add_metrics "$name" 0
    FAILED=1
  fi
}

# Left behind when an earlier run was killed
find "$BACKUP_DIR" -maxdepth 1 -type f -name "$HOSTNAME-*.sqlc.xz.partial" -mtime +0 -delete

# Databases that do not allow connections cannot be dumped.
if ! databases=$(psql -AtU postgres -c "SELECT datname FROM pg_database WHERE NOT datistemplate AND datallowconn"); then
  echo "Failed to list the databases - failing backup!" >&2
  # Mark everything the last run knew about as failed
  if [ -s "$METRICS_FILE" ]; then
    write_metrics "$(sed '/^linuxaid_db_backup_last_run_success/s/ 1$/ 0/' "$METRICS_FILE")"
  fi
  exit 1
fi

dump globals plain pg_dumpall -Upostgres -g
while IFS= read -r db <&3; do
  [ -n "$db" ] || continue
  dump "$db" custom pg_dump -Upostgres --format=c "$db"
done 3<<<"$databases"

write_metrics "$METRICS"

if [ "$FAILED" -ne 0 ]; then
  echo "Backup had failures, keeping all old dumps." >&2
  exit 1
fi

# Tells pgsql-backup-push that this run is whole and can be copied off the server
touch "$BACKUP_DIR/$HOSTNAME-$DATE.complete"

find "$BACKUP_DIR" -type f -mtime +"$KEEP_DAYS" -delete
