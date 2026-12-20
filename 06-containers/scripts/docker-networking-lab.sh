#!/usr/bin/env bash
# Inspect Docker's default bridge, veth pairs and a macvlan network.
# Usage: sudo ./docker-networking-lab.sh [parent-interface]
set -euo pipefail

PARENT="${1:-eth0}"

echo "== docker0 / host interfaces =="
ip -brief addr show

echo "== docker networks =="
docker network ls
docker network inspect bridge --format '{{json .IPAM.Config}}'

echo "== run a demo container =="
docker rm -f demo >/dev/null 2>&1 || true
docker run -d --name demo nginx >/dev/null
docker inspect demo --format '{{json .NetworkSettings.Networks}}'

echo "== veth pairs on the host =="
ip link show type veth

echo "== macvlan network (optional) =="
docker network rm macnet >/dev/null 2>&1 || true
docker network create -d macvlan \
  --subnet=192.168.1.0/24 \
  --gateway=192.168.1.1 \
  -o "parent=$PARENT" \
  macnet
docker network inspect macnet --format '{{json .Options}}'

docker rm -f demo >/dev/null 2>&1 || true
