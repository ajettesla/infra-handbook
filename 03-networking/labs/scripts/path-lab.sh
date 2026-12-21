#!/usr/bin/env bash
# An isolated two-VLAN lab. No host interfaces, routes, resolver or firewall are changed.
set -euo pipefail
(( EUID == 0 )) || { echo 'Run in a private Linux VM with sudo.' >&2; exit 1; }
for tool in ip bridge ping dnsmasq busybox dig curl python3 sysctl; do
    command -v "$tool" >/dev/null || { echo "Missing $tool" >&2; exit 1; }
done
base="hbnet-$$"
a="$base-a" d="$base-d" sw="$base-sw" r="$base-r" w="$base-w"
lab=$(mktemp -d)
made=()
children=()
cleanup() {
    local pid ns
    for pid in "${children[@]}"; do
        kill "$pid" 2>/dev/null || true
        wait "$pid" 2>/dev/null || true
    done
    for ns in "${made[@]}"; do
        ip netns del "$ns" || echo "Inspect remaining namespace $ns" >&2
    done
    rm -f -- "$lab/www/index.html" "$lab/web.log" "$lab/dns.log" "$lab/lease.sh"
    rmdir "$lab/www" "$lab"
}
trap cleanup EXIT
mkdir "$lab/www"
trap 'exit 130' INT
trap 'exit 143' TERM
run() {
    local ns=$1
    shift
    ip netns exec "$ns" "$@"
}
for ns in "$sw" "$r" "$a" "$w" "$d"; do
    ip netns add "$ns"
    made+=("$ns")
    ip -n "$ns" link set lo up
done
ip -n "$sw" link add br0 type bridge vlan_filtering 1 vlan_default_pvid 0
ip -n "$sw" link set br0 up
cable() {
    local device=$1 port=$2 vlan=$3
    ip -n "$sw" link add "$port" type veth peer name eth0 netns "$device"
    ip -n "$sw" link set "$port" master br0
    ip -n "$sw" link set "$port" up
    ip -n "$device" link set eth0 up
    if [[ "$vlan" != trunk ]]; then
        run "$sw" bridge vlan add dev "$port" vid "$vlan" pvid untagged
    fi
}
cable "$a" pa 10
cable "$d" pd 10
cable "$w" pw 20
cable "$r" pr trunk
for vlan in 10 20; do
    run "$sw" bridge vlan add dev pr vid "$vlan"
    ip -n "$r" link add link eth0 name "eth0.$vlan" type vlan id "$vlan"
    ip -n "$r" addr add "10.77.$vlan.1/24" dev "eth0.$vlan"
    ip -n "$r" link set "eth0.$vlan" up
done
ip -n "$a" addr add 10.77.10.10/24 dev eth0
ip -n "$w" addr add 10.77.20.10/24 dev eth0
ip -n "$a" route add default via 10.77.10.1
ip -n "$w" route add default via 10.77.20.1
run "$r" sysctl -qw net.ipv4.ip_forward=1
run "$sw" bridge vlan show
ip -n "$a" route get 10.77.20.10
run "$a" ping -c 1 -W 2 10.77.20.10 >/dev/null
echo 'PASS tagged trunk and routed ping'
ip -n "$a" neigh show
run "$sw" bridge fdb show br br0 dynamic
# No resolver changes. DHCP offers are recorded without touching the host filesystem.
run "$r" dnsmasq --conf-file=/dev/null --no-daemon --no-hosts --no-resolv \
    --interface=eth0.10 --bind-interfaces --local=/lab.test/ \
    --host-record=book.lab.test,10.77.20.10 --leasefile-ro \
    --dhcp-range=10.77.10.100,10.77.10.150,255.255.255.0,5m \
    --dhcp-option=3,10.77.10.1 --dhcp-option=6,10.77.10.1 >"$lab/dns.log" 2>&1 &
children+=("$!")
printf 'network-book-ok\n' >"$lab/www/index.html"
run "$w" python3 -u -m http.server 8080 --bind 10.77.20.10 --directory "$lab/www" >"$lab/web.log" 2>&1 &
children+=("$!")
query() { run "$a" dig +short +time=1 +tries=1 @10.77.10.1 book.lab.test. A "$@"; }
page() {
    run "$a" curl -q --noproxy '*' --silent --show-error --fail --max-time 3 \
        --resolve "book.lab.test:8080:$address" http://book.lab.test:8080/
}
for unused in {1..20}; do
    address=$(query 2>/dev/null || true)
    if [[ $address == 10.77.20.10 ]] && [[ $(page 2>/dev/null || true) == network-book-ok ]]; then break; fi
    sleep 0.25
done
if [[ $address != 10.77.20.10 ]] || [[ $(query +tcp) != "$address" ]]; then
    cat "$lab/dns.log" >&2
    exit 1
fi
[[ $(page) == network-book-ok ]] || { cat "$lab/web.log" >&2; exit 1; }
echo 'PASS DNS over UDP and TCP and HTTP response'
cat >"$lab/lease.sh" <<'LEASE'
#!/bin/sh
case "$1" in
    bound|renew) printf 'lease %s router %s dns %s\n' "$ip" "$router" "$dns" ;;
esac
exit 0
LEASE
chmod 700 "$lab/lease.sh"
lease=$(run "$d" busybox udhcpc -i eth0 -f -n -q -t 4 -T 2 -s "$lab/lease.sh") || { cat "$lab/dns.log" >&2; exit 1; }
printf '%s\n' "$lease"
grep -Eq 'lease 10\.77\.10\.(1[0-4][0-9]|150) router 10\.77\.10\.1 +dns 10\.77\.10\.1' <<<"$lease"
echo 'PASS DHCP lease, gateway and resolver options'
ip -n "$w" route del default via 10.77.20.1
if ip -n "$w" route get 10.77.10.10 2>/dev/null || page >/dev/null 2>&1; then
    echo 'Unexpected reply without a return route' >&2
    exit 1
fi
[[ $(query) == 10.77.20.10 ]]
echo 'PASS DNS still works while the web return route is absent'
ip -n "$w" route add default via 10.77.20.1
[[ $(page) == network-book-ok ]]
echo 'PASS restored return route and fresh HTTP response'
if [[ ${1:-} == --inspect ]]; then
    printf 'Open a second terminal. Use sudo ip netns exec %s ip route, for example.\n' "$a"
    printf 'A=%s D=%s SW=%s R=%s W=%s\n' "$a" "$d" "$sw" "$r" "$w"
    read -r -p 'Press Enter to remove this lab. ' answer
fi
