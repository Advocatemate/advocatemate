#!/usr/bin/env bash
# Creates the AdvocateMate DigitalOcean stack (safe to re-run: existing pieces are reused):
#   * Managed PostgreSQL 16 cluster (1 vCPU / 1 GB / 10 GB, Bangalore, private network)
#   * one Droplet (s-2vcpu-4gb, Ubuntu 24.04, Docker) with a Reserved IP; ports 80/443/22 open
#   * a production .env with fresh secrets
# State (IPs, IDs, .env) goes to $STATE_DIR (default ~/dev/do-advocatemate), never into the repo.
#
# Prerequisites:
#   1. Install doctl:  https://docs.digitalocean.com/reference/doctl/how-to/install/
#   2. Authenticate:   doctl auth init
#   3. Run:
#        GOOGLE_CLIENT_IDS=<web client id> bash infrastructure/digitalocean/provision.sh
set -euo pipefail

: "${GOOGLE_CLIENT_IDS:?set GOOGLE_CLIENT_IDS to the Google Web OAuth client id}"
REGION="${DO_REGION:-blr1}"
DROPLET_SIZE="${DROPLET_SIZE:-s-2vcpu-4gb}"
DB_SIZE="${DB_SIZE:-db-s-1vcpu-1gb}"
NAME="advocatemate"
STATE_DIR="${STATE_DIR:-$HOME/dev/do-advocatemate}"
STATE="$STATE_DIR/state.env"
HERE="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$STATE_DIR"
touch "$STATE"
# shellcheck disable=SC1090
source "$STATE"

save() { grep -v "^$1=" "$STATE" > "$STATE.tmp" || true; echo "$1=$2" >> "$STATE.tmp"; mv "$STATE.tmp" "$STATE"; eval "$1=\$2"; }
log() { printf '\n==> %s\n' "$*"; }

# winget installs doctl here; new shells get it on PATH, older ones may not
if ! command -v doctl >/dev/null && [[ -n "${LOCALAPPDATA:-}" ]]; then
  PATH="$PATH:$(cygpath -u "$LOCALAPPDATA")/Microsoft/WinGet/Packages/DigitalOcean.Doctl_Microsoft.Winget.Source_8wekyb3d8bbwe"
fi
log "Verifying doctl authentication"
doctl account get -o text --no-header || { echo "Run 'doctl auth init' first." >&2; exit 1; }

# --- SSH key ---
log "SSH key"
KEY="$STATE_DIR/$NAME"
if [[ ! -s "$KEY" ]]; then
  ssh-keygen -t ed25519 -f "$KEY" -N "" -C "$NAME-deploy"
fi
# Upload to DigitalOcean if not already there
if [[ -z "${SSH_KEY_ID:-}" ]]; then
  FINGERPRINT=$(ssh-keygen -lf "$KEY.pub" -E md5 | awk '{print $2}' | sed 's/MD5://')
  SSH_KEY_ID=$(doctl compute ssh-key list -o text --no-header | grep "$FINGERPRINT" | awk '{print $1}' || true)
  if [[ -z "$SSH_KEY_ID" ]]; then
    SSH_KEY_ID=$(doctl compute ssh-key import "$NAME-deploy" --public-key-file "$KEY.pub" -o text --no-header | awk '{print $1}')
  fi
  save SSH_KEY_ID "$SSH_KEY_ID"
fi
echo "SSH key $SSH_KEY_ID ($KEY)"

# --- Managed PostgreSQL 16 ---
log "Managed PostgreSQL 16"
if [[ -z "${DB_CLUSTER_ID:-}" ]]; then
  DB_CLUSTER_ID=$(doctl databases list --format ID,Name --no-header | awk -v n="$NAME-db" '$2==n {print $1}' || true)
fi
if [[ -z "$DB_CLUSTER_ID" ]]; then
  # `databases create` takes no --format/--no-header in doctl 2.x: create, then look the ID up
  doctl databases create "$NAME-db" \
    --engine pg --version 16 --region "$REGION" --size "$DB_SIZE" --num-nodes 1 >/dev/null
  DB_CLUSTER_ID=$(doctl databases list --format ID,Name --no-header | awk -v n="$NAME-db" '$2==n {print $1}')
  [[ -n "$DB_CLUSTER_ID" ]] || { echo "Database cluster was not created" >&2; exit 1; }
  save DB_CLUSTER_ID "$DB_CLUSTER_ID"
  echo "Created database cluster $DB_CLUSTER_ID (provisioning takes ~5 minutes)"
else
  save DB_CLUSTER_ID "$DB_CLUSTER_ID"
  echo "Reusing database cluster $DB_CLUSTER_ID"
fi

# --- Droplet ---
log "Droplet"
if [[ -z "${DROPLET_ID:-}" ]]; then
  DROPLET_ID=$(doctl compute droplet list --tag-name "$NAME" -o text --no-header | awk '{print $1}' || true)
fi
if [[ -z "$DROPLET_ID" ]]; then
  DROPLET_ID=$(doctl compute droplet create "$NAME-api" \
    --region "$REGION" --size "$DROPLET_SIZE" --image ubuntu-24-04-x64 \
    --ssh-keys "$SSH_KEY_ID" --user-data-file "$HERE/user-data.sh" \
    --tag-name "$NAME" --enable-monitoring --enable-private-networking \
    --wait -o text --no-header | awk '{print $1}')
  save DROPLET_ID "$DROPLET_ID"
  echo "Created Droplet $DROPLET_ID"
else
  save DROPLET_ID "$DROPLET_ID"
  echo "Reusing Droplet $DROPLET_ID"
fi

# --- Reserved IP ---
log "Reserved IP"
if [[ -z "${RESERVED_IP:-}" ]]; then
  RESERVED_IP=$(doctl compute reserved-ip list -o text --no-header | grep "$DROPLET_ID" | awk '{print $1}' || true)
fi
if [[ -z "$RESERVED_IP" ]]; then
  RESERVED_IP=$(doctl compute reserved-ip create --droplet-id "$DROPLET_ID" -o text --no-header | awk '{print $1}')
  save RESERVED_IP "$RESERVED_IP"
  echo "Created Reserved IP $RESERVED_IP"
else
  save RESERVED_IP "$RESERVED_IP"
  echo "Reusing Reserved IP $RESERVED_IP"
fi

# --- Firewall ---
log "Firewall"
FW_ID=$(doctl compute firewall list -o text --no-header | grep "$NAME" | awk '{print $1}' || true)
if [[ -z "$FW_ID" ]]; then
  FW_ID=$(doctl compute firewall create --name "$NAME" \
    --droplet-ids "$DROPLET_ID" \
    --inbound-rules "protocol:tcp,ports:22,address:0.0.0.0/0,address:::/0 protocol:tcp,ports:80,address:0.0.0.0/0,address:::/0 protocol:tcp,ports:443,address:0.0.0.0/0,address:::/0 protocol:udp,ports:443,address:0.0.0.0/0,address:::/0" \
    --outbound-rules "protocol:tcp,ports:all,address:0.0.0.0/0,address:::/0 protocol:udp,ports:all,address:0.0.0.0/0,address:::/0 protocol:icmp,address:0.0.0.0/0,address:::/0" \
    -o text --no-header | awk '{print $1}')
  save FW_ID "$FW_ID"
  echo "Created firewall $FW_ID"
else
  save FW_ID "$FW_ID"
  echo "Reusing firewall $FW_ID"
fi

# --- Restrict database to Droplet ---
log "Restricting database access to the Droplet"
doctl databases firewalls append "$DB_CLUSTER_ID" --rule "droplet:$DROPLET_ID" 2>/dev/null || true
echo "Database accepts connections only from $NAME-api Droplet"

# --- Wait for database ---
log "Waiting for database to be ready"
for i in $(seq 1 60); do
  STATUS=$(doctl databases get "$DB_CLUSTER_ID" --format Status --no-header)
  if [[ "$STATUS" == "online" ]]; then break; fi
  printf "."; sleep 10
done
echo ""
[[ "$STATUS" == "online" ]] || { echo "Database is still '$STATUS' after 10 minutes; re-run this script later." >&2; exit 1; }

# --- Get database connection details ---
log "Database connection details"
DB_HOST=$(doctl databases connection "$DB_CLUSTER_ID" --format Host --no-header)
DB_PORT=$(doctl databases connection "$DB_CLUSTER_ID" --format Port --no-header)
DB_USER=$(doctl databases connection "$DB_CLUSTER_ID" --format User --no-header)
DB_PASSWORD_VAL=$(doctl databases connection "$DB_CLUSTER_ID" --format Password --no-header --show)
DB_NAME=$(doctl databases connection "$DB_CLUSTER_ID" --format Database --no-header)
# Prefer private host (within the VPC, free bandwidth)
DB_PRIVATE_HOST=$(doctl databases connection "$DB_CLUSTER_ID" --private --format Host --no-header 2>/dev/null || echo "$DB_HOST")
if [[ -z "$DB_PRIVATE_HOST" ]] || [[ "$DB_PRIVATE_HOST" == "None" ]]; then
  DB_PRIVATE_HOST="$DB_HOST"
fi
save DB_HOST "$DB_PRIVATE_HOST"
echo "Host: $DB_PRIVATE_HOST  Port: $DB_PORT"

# Create the advocatemate database (the default database is defaultdb)
log "Creating advocatemate database"
doctl databases db create "$DB_CLUSTER_ID" advocatemate 2>/dev/null || echo "Database 'advocatemate' already exists"

# --- Build .env ---
log "Production .env"
ENV_FILE="$STATE_DIR/.env"
secret() { openssl rand -base64 48 | tr -d '\n/+='; }
DASHED_IP="${RESERVED_IP//./-}"
API_DOMAIN_VAL="${API_DOMAIN_OVERRIDE:-$DASHED_IP.sslip.io}"
save PUBLIC_IP "$RESERVED_IP"
save API_DOMAIN "$API_DOMAIN_VAL"

if [[ ! -s "$ENV_FILE" ]]; then
  cat > "$ENV_FILE" <<EOF
ENVIRONMENT=production
LOG_LEVEL=INFO
API_DOMAIN=$API_DOMAIN_VAL
DATABASE_URL=postgresql+psycopg://$DB_USER:$DB_PASSWORD_VAL@$DB_PRIVATE_HOST:$DB_PORT/advocatemate?sslmode=require
JWT_SECRET=$(secret)
OTP_HASH_SECRET=$(secret)
OTP_PROVIDER=disabled
GOOGLE_CLIENT_IDS=$GOOGLE_CLIENT_IDS
ADMIN_MOBILE_API_ENABLED=true
ADMIN_MOBILE_GOOGLE_CLIENT_IDS=${ADMIN_MOBILE_GOOGLE_CLIENT_IDS:-$GOOGLE_CLIENT_IDS}
ADMIN_API_ENABLED=false
UPSTREAM_ENABLED=true
WEB_CONCURRENCY=2
ENRICHMENT_CONCURRENCY=2
EOF
else
  sed -i "s|^API_DOMAIN=.*|API_DOMAIN=$API_DOMAIN_VAL|" "$ENV_FILE"
fi
echo "$ENV_FILE"

log "Done"
echo ""
echo "Resources:"
echo "  Droplet:    $DROPLET_ID ($DROPLET_SIZE in $REGION)"
echo "  IP:         $RESERVED_IP"
echo "  Database:   $DB_CLUSTER_ID"
echo "  API domain: https://$API_DOMAIN_VAL"
echo "  State dir:  $STATE_DIR"
echo ""
echo "Next: bash infrastructure/digitalocean/deploy.sh"
