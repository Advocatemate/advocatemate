#!/usr/bin/env bash
# Ships the backend to the DigitalOcean Droplet and (re)starts the stack. Run again after every backend change.
#   bash infrastructure/digitalocean/deploy.sh
set -euo pipefail
STATE_DIR="${STATE_DIR:-$HOME/dev/do-advocatemate}"
# shellcheck disable=SC1091
source "$STATE_DIR/state.env"
REPO="$(cd "$(dirname "$0")/../.." && pwd)"
KEY="$STATE_DIR/advocatemate"
SSH=(ssh -i "$KEY" -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile="$STATE_DIR/known_hosts" "root@$PUBLIC_IP")
SCP=(scp -i "$KEY" -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile="$STATE_DIR/known_hosts")
BUNDLE="$STATE_DIR/advocatemate-deploy.tgz"

echo "==> Packing backend ($(git -C "$REPO" rev-parse --short HEAD))"
tar -czf "$BUNDLE" -C "$REPO" \
  --exclude='backend/.venv' --exclude='backend/var' --exclude='backend/tests' \
  --exclude='__pycache__' --exclude='.pytest_cache' --exclude='.ruff_cache' --exclude='backend/.env' \
  backend infrastructure/digitalocean

echo "==> Uploading to $PUBLIC_IP"
"${SCP[@]}" "$BUNDLE" "root@$PUBLIC_IP:/tmp/advocatemate-deploy.tgz"
"${SCP[@]}" "$STATE_DIR/.env" "root@$PUBLIC_IP:/tmp/advocatemate.env"
# Firebase service-account key for push (FCM); kept in ~/advocatemate/secrets, readable only by the app user (uid 10001)
FCM_KEY="${FCM_KEY:-$STATE_DIR/firebase-adminsdk.json}"
if [[ -s "$FCM_KEY" ]]; then
  "${SSH[@]}" 'mkdir -p ~/advocatemate/secrets && chmod 700 ~/advocatemate/secrets'
  "${SCP[@]}" "$FCM_KEY" "root@$PUBLIC_IP:advocatemate/secrets/fcm.json"
  "${SSH[@]}" 'chown 10001 ~/advocatemate/secrets/fcm.json && chmod 400 ~/advocatemate/secrets/fcm.json && chown 10001 ~/advocatemate/secrets'
fi

echo "==> Building and starting"
"${SSH[@]}" bash -s <<'EOF'
set -euo pipefail
cloud-init status --wait >/dev/null || true   # first boot installs Docker
mkdir -p ~/advocatemate/secrets && cd ~/advocatemate
rm -rf backend.new && mkdir backend.new && tar -xzf /tmp/advocatemate-deploy.tgz -C backend.new
rm -rf backend infrastructure && mv backend.new/backend backend.new/infrastructure . && rmdir backend.new
install -m 600 /tmp/advocatemate.env infrastructure/digitalocean/.env
rm -f /tmp/advocatemate-deploy.tgz /tmp/advocatemate.env
cd infrastructure/digitalocean
docker compose up -d --build --remove-orphans
docker image prune -f >/dev/null
for i in $(seq 1 40); do
  if docker compose exec -T api curl -fsS http://localhost:8000/health/ready >/dev/null 2>&1; then break; fi
  sleep 3
done
docker compose ps
docker compose exec -T api curl -fsS http://localhost:8000/health/ready; echo
EOF
echo "==> Checking https://$API_DOMAIN/health/ready from this PC"
for i in $(seq 1 20); do
  if curl -fsS "https://$API_DOMAIN/health/ready"; then echo; echo "Live: https://$API_DOMAIN"; exit 0; fi
  sleep 6
done
echo "HTTPS not answering yet (certificate may still be issuing): ssh in and run 'docker compose logs caddy'" >&2
exit 1
