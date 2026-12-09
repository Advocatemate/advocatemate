#!/usr/bin/env bash
# Copies the local development database (pgserver, advocatemate_dev) into the Managed PostgreSQL database.
# Run it once, AFTER provision.sh and BEFORE the first deploy.sh, while the managed database is still empty.
# The dump goes local -> Droplet (SSH) -> Managed PostgreSQL, because the database only accepts the Droplet.
#   bash infrastructure/digitalocean/migrate-data.sh            (LOCAL_DB=... to pick another local database)
#   FORCE=1 bash infrastructure/digitalocean/migrate-data.sh    overwrite tables that already exist there
set -euo pipefail
STATE_DIR="${STATE_DIR:-$HOME/dev/do-advocatemate}"
# shellcheck disable=SC1091
source "$STATE_DIR/state.env"
REPO="$(cd "$(dirname "$0")/../.." && pwd)"
BACKEND="$REPO/backend"
BIN="$BACKEND/.venv/Lib/site-packages/pgserver/pginstall/bin"
LOCAL_DB="${LOCAL_DB:-advocatemate_dev}"
KEY="$STATE_DIR/advocatemate"
SSH=(ssh -i "$KEY" -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile="$STATE_DIR/known_hosts" "root@$PUBLIC_IP")
SCP=(scp -i "$KEY" -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile="$STATE_DIR/known_hosts")

# libpq URL for the managed database, taken from the production .env (drop SQLAlchemy's +psycopg driver tag)
REMOTE_URL=$(grep '^DATABASE_URL=' "$STATE_DIR/.env" | cut -d= -f2- | sed 's#^postgresql+psycopg://#postgresql://#')
[[ -n "$REMOTE_URL" ]] || { echo "DATABASE_URL missing from $STATE_DIR/.env; run provision.sh first." >&2; exit 1; }

echo "==> Dumping local $LOCAL_DB"
URI=$(cd "$BACKEND" && .venv/Scripts/python.exe -c "import pgserver,os;print(pgserver.get_server(os.path.abspath('var/pgdata'),cleanup_mode=None).get_uri())" | tail -1 | tr -d '\r')
URI="${URI%/postgres}/$LOCAL_DB"
DUMP="$STATE_DIR/${LOCAL_DB}_to_do_$(date +%Y%m%d_%H%M%S).dump"
"$BIN/pg_dump.exe" -Fc --no-owner --no-acl -d "$URI" -f "$DUMP"
ls -lh "$DUMP"

echo "==> Waiting for the Droplet's first-boot setup"
"${SSH[@]}" 'cloud-init status --wait >/dev/null || true; command -v pg_restore'

echo "==> Uploading and restoring into Managed PostgreSQL"
"${SCP[@]}" "$DUMP" "root@$PUBLIC_IP:/tmp/advocatemate.dump"
"${SSH[@]}" bash -s <<EOF
set -euo pipefail
DB='$REMOTE_URL'
if psql "\$DB" -Atc "select 1 from information_schema.tables where table_name='alembic_version'" | grep -q 1 && [ "${FORCE:-}" != 1 ]; then
  echo "The managed database already has the AdvocateMate tables; nothing restored (FORCE=1 to overwrite)." >&2
  rm -f /tmp/advocatemate.dump; exit 1
fi
pg_restore --no-owner --no-acl --clean --if-exists --exit-on-error -d "\$DB" /tmp/advocatemate.dump
rm -f /tmp/advocatemate.dump
echo "alembic version: \$(psql "\$DB" -Atc 'select version_num from alembic_version')"
echo "tables: \$(psql "\$DB" -Atc "select count(*) from information_schema.tables where table_schema='public'")"
EOF
echo "==> Data copied. Local dump kept at $DUMP"
