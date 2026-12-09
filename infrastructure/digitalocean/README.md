# AdvocateMate — DigitalOcean Deployment

One Droplet (2 vCPU / 4 GB) runs the API, workers, Redis and Caddy (HTTPS).
The database is a DigitalOcean Managed PostgreSQL 16 cluster, accessed over the private VPC.

## Prerequisites

| Tool | Install |
|------|---------|
| `doctl` | `winget install DigitalOcean.Doctl` or [docs.digitalocean.com/reference/doctl/how-to/install](https://docs.digitalocean.com/reference/doctl/how-to/install/) |
| Git Bash | comes with Git for Windows |
| `openssl` | comes with Git Bash |

Authenticate once:

```sh
doctl auth init          # paste your API token from cloud.digitalocean.com/account/api/tokens
```

## Provision (first time)

Creates the Droplet, Managed Database, Reserved IP, firewall and production `.env`:

```sh
GOOGLE_CLIENT_IDS=<your-web-oauth-client-id> bash infrastructure/digitalocean/provision.sh
```

State (SSH key, IDs, `.env`) is saved to `~/dev/do-advocatemate/`, never committed.

`DROPLET_SIZE=s-1vcpu-2gb` picks the smaller $12 Droplet (what production runs today).

## Copy existing data (first time only)

Copies the local development database into the empty managed database, through the Droplet.
Run it after `provision.sh` and before the first `deploy.sh` (`FORCE=1` overwrites; stop api/workers first):

```sh
bash infrastructure/digitalocean/migrate-data.sh
```

## Deploy (every code change)

Ships the backend, rebuilds containers, runs migrations and verifies the health check:

```sh
bash infrastructure/digitalocean/deploy.sh
```

## Push notifications (FCM)

Put the Firebase service-account key at `~/dev/do-advocatemate/firebase-adminsdk.json` (or set `FCM_KEY=<path>`),
add to `~/dev/do-advocatemate/.env`:

```sh
FCM_ENABLED=true
FCM_CREDENTIALS_FILE=/run/secrets/advocatemate/fcm.json
```

and re-deploy. `deploy.sh` uploads the key to `~/advocatemate/secrets/fcm.json` on the Droplet (outside the
code folders, readable only by the app user); the image is always built with `firebase-admin`.

## Custom domain

1. Point `api.advocatemate.com` → the Reserved IP (A record, TTL 300)
2. Set `API_DOMAIN_OVERRIDE=api.advocatemate.com` before running `provision.sh`, or edit `API_DOMAIN` in `~/dev/do-advocatemate/.env`
3. Re-deploy: `bash infrastructure/digitalocean/deploy.sh`

Caddy obtains the Let's Encrypt certificate automatically on first request.

## SSH into the Droplet

```sh
ssh -i ~/dev/do-advocatemate/advocatemate root@<droplet-ip>
```

## Estimated monthly cost

| Resource | Spec | Cost |
|----------|------|------|
| Droplet | s-2vcpu-4gb (BLR1) | $24 |
| Managed PostgreSQL | db-s-1vcpu-1gb | $15 |
| Reserved IP | (free while attached) | $0 |
| Bandwidth | 4 TB included | $0 |
| Droplet backups | optional, 20% of Droplet | $4.80 |
| **Total** | | **~$44/month** |
