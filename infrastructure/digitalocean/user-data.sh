#!/bin/bash
# First-boot setup for the AdvocateMate DigitalOcean Droplet (Ubuntu 24.04): swap, Docker, Postgres client tools.
set -eux
if [ ! -f /swapfile ]; then
  fallocate -l 2G /swapfile && chmod 600 /swapfile && mkswap /swapfile && swapon /swapfile
  echo '/swapfile none swap sw 0 0' >> /etc/fstab
fi
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y docker.io docker-compose-v2 postgresql-client-16 unattended-upgrades
systemctl enable --now docker
usermod -aG docker root
mkdir -p /root/advocatemate
