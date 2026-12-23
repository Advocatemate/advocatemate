#!/bin/sh
set -e

# Each worker process runs one task at a time, so it needs few database connections (see DB_POOL_SIZE in config).
case "$1" in
  worker-*) export DB_POOL_SIZE="${DB_POOL_SIZE:-2}" ;;
esac

case "$1" in
  api)
    alembic upgrade head
    exec uvicorn app.main:app --host 0.0.0.0 --port 8000 --proxy-headers --forwarded-allow-ips="${FORWARDED_ALLOW_IPS:-127.0.0.1}" --workers "${WEB_CONCURRENCY:-2}"
    ;;
  worker-enrichment)
    exec celery -A app.workers.celery_app worker -Q enrichment -c "${ENRICHMENT_CONCURRENCY:-2}" --loglevel=INFO
    ;;
  worker-sync)
    exec celery -A app.workers.celery_app worker -Q sync,default -c 1 --loglevel=INFO
    ;;
  beat)
    exec celery -A app.workers.celery_app beat --loglevel=INFO --schedule /tmp/celerybeat-schedule
    ;;
  migrate)
    exec alembic upgrade head
    ;;
  *)
    exec "$@"
    ;;
esac
