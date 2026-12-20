#!/usr/bin/env bash
# Two isolated hosts, their own bridge and no connection to a physical interface.
set -euo pipefail
(( EUID == 0 )) || { echo "Use a disposable Linux VM with root network permissions." >&2; exit 1; }
for tool in ip ping bridge; do command -v "$tool" >/dev/null; done
left=hl$$
right=hr$$
sw=hs$$
made=()
cleanup() {
  local i
  for i in "${made[@]}"; do
    ip netns del "$i" || echo "Inspect remaining namespace $i" >&2
  done
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
for ns in "$sw" "$left" "$right"; do
  ip netns add "$ns"
  made+=("$ns")
  ip -n "$ns" link set lo up
done
ip -n "$sw" link add br0 type bridge
ip -n "$sw" link set br0 up
connect_host() {
  local ns=$1 port=$2 address=$3
  ip -n "$sw" link add "$port" type veth peer name eth0 netns "$ns"
  ip -n "$sw" link set "$port" master br0
  ip -n "$sw" link set "$port" up
  ip -n "$ns" addr add "$address/24" dev eth0
  ip -n "$ns" link set eth0 up
}
connect_host "$left" p1 192.0.2.10
connect_host "$right" p2 192.0.2.20
ip netns exec "$left" ping -c 2 -W 2 192.0.2.20
ip -n "$left" neigh
ip netns exec "$sw" bridge fdb show br br0
ip -n "$sw" link set p2 down
if ip netns exec "$left" ping -c 1 -W 1 192.0.2.20; then
  echo 'Unexpected reachability on the disconnected port' >&2
  exit 1
fi
ip -n "$sw" link set p2 up
ip netns exec "$left" ping -c 2 -W 2 192.0.2.20
echo 'Bridge passed connectivity, disconnection and recovery tests.'
