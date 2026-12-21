#!/usr/bin/env bash
# Two isolated Linux hosts. Use temporary in-memory keys and no host routes.
set -euo pipefail
(( EUID == 0 )) || { echo "Run with sudo in a disposable lab VM." >&2; exit 1; }
for tool in ip wg ping; do
    command -v "$tool" >/dev/null || { echo "Missing tool: $tool" >&2; exit 1; }
done

left="hbwg-$$-left"
right="hbwg-$$-right"
created=()
cleanup() {
    local ns failed=0
    for ns in "${created[@]}"; do
        ip netns del "$ns" || { echo "Check remaining namespace $ns" >&2; failed=1; }
    done
    return "$failed"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
for ns in "$left" "$right"; do
    ip netns add "$ns"
    created+=("$ns")
    ip -n "$ns" link set lo up
done

ip -n "$left" link add under0 type veth peer name under1 netns "$right"
ip -n "$left" address add 192.0.2.10/24 dev under0
ip -n "$right" address add 192.0.2.20/24 dev under1
ip -n "$left" link set under0 up
ip -n "$right" link set under1 up
probe() {
    ip netns exec "$left" ping -n -c 1 -W 2 "$1" >/dev/null
}
probe 192.0.2.20
echo 'PASS WireGuard outer network'

make_endpoint() {
    local ns=$1 address=$2
    ip -n "$ns" link add book0 type wireguard
    # Only the public key leaves this helper. Never print the private key.
    wg genkey | ip netns exec "$ns" wg set book0 listen-port 51820 private-key /dev/stdin
    ip -n "$ns" address add "$address/24" dev book0
    ip -n "$ns" link set book0 up
}
make_endpoint "$left" 10.88.0.1
make_endpoint "$right" 10.88.0.2
left_key=$(ip netns exec "$left" wg show book0 public-key)
right_key=$(ip netns exec "$right" wg show book0 public-key)
ip netns exec "$left" wg set book0 peer "$right_key" allowed-ips 10.88.0.2/32 endpoint 192.0.2.20:51820
ip netns exec "$right" wg set book0 peer "$left_key" allowed-ips 10.88.0.1/32 endpoint 192.0.2.10:51820
ip -n "$left" route get 10.88.0.2
probe 10.88.0.2
ip netns exec "$left" wg show book0 latest-handshakes
ip netns exec "$left" wg show book0 transfer
echo 'PASS WireGuard inner request and reply'

# Replace the allowed source on the receiving side only. Leave both routes in place.
ip netns exec "$right" wg set book0 peer "$left_key" allowed-ips 10.88.0.3/32
probe 192.0.2.20
if probe 10.88.0.2; then
    echo 'Unexpected reply with incorrect inner source policy' >&2
    exit 1
fi
echo 'PASS outer path still works while the inner source is excluded'
ip netns exec "$right" wg set book0 peer "$left_key" allowed-ips 10.88.0.1/32
probe 10.88.0.2
echo 'PASS restored WireGuard peer policy'

