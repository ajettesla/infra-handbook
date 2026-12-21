"""Check chapter order, lab addressing and relationships between device examples."""
from ipaddress import ip_interface, ip_network
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[2]
BOOK = ROOT / "overview/docs/00-index.md"
text = BOOK.read_text(encoding="utf-8")


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def example(name, *lines):
    path = ROOT / name
    commands = {line.strip() for line in path.read_text(encoding="utf-8").splitlines()}
    for line in lines:
        require(line in commands, f"Missing in {name}: {line}")


require(list(ROOT.rglob("docs/*.md")) == [BOOK], "Expected one networking book")
require("](@" not in text and text.count("```") % 2 == 0, "Incomplete link or code block")
parts = re.split(r"^## Part (\d+) (\w+)$", text, flags=re.MULTILINE)
require(parts[1::3] == [str(i) for i in range(1, 11)], "Check part order")
for part, name, body in zip(parts[1::3], parts[2::3], parts[3::3]):
    require(f"](#part-{part}-{name.lower()})" in parts[0], f"Missing contents link for {part}")
    headings = re.findall(r"^### (\d+\.\d+) ", body, re.MULTILINE)
    expected = [f"{part}.{i + 1}" for i in range(len(headings))]
    require(headings and headings == expected, f"Check numbering in Part {part}")

configs = sorted(ROOT.rglob("config/*.cfg"))
require(configs, "No device templates found")
for cfg in configs:
    relative = cfg.relative_to(ROOT.parent).as_posix()
    require(relative in text or f"{relative.rsplit('/', 1)[0]})" in text,
            f"No book link to {relative} or its configuration folder")
    lines = cfg.read_text(encoding="utf-8").splitlines()
    require(any(line.strip() and not line.startswith("!") for line in lines), f"Empty example {cfg}")
    for line in lines:
        m = re.fullmatch(r"\s*ip address ([\d.]+) ([\d.]+)", line)
        if m:
            address = ip_interface(f"{m[1]}/{m[2]}")
            if address.network.prefixlen < 31:
                require(address.ip not in (address.network.network_address, address.network.broadcast_address),
                        f"Invalid interface on {cfg}: {address}")

allocations = re.findall(r"^\| (?:\d+ hosts|Reserve) \| `([\d./]+)` \| \.(\d+)–\.(\d+) \| \.(\d+) \|$",
                         text, re.MULTILINE)
pool = ip_network("10.77.30.0/24")
used = set()
for block, first, last, end in allocations:
    network = ip_network(block)
    require(network.subnet_of(pool) and used.isdisjoint(network), f"Overlapping or misplaced {block}")
    require([str(a).split(".")[-1] for a in (network[1], network[-2], network[-1])] == [first, last, end],
            f"Check host range in {block}")
    used.update(network)
require(len(used) == pool.num_addresses, "Address plan must include the reserve")

example("cisco-ios/config/switch-baseline.cfg", "switchport trunk allowed vlan 10,20")
example("cisco-ios/config/router-on-a-stick.cfg", "encapsulation dot1Q 10", "encapsulation dot1Q 20",
        "ip dhcp excluded-address 10.77.10.1 10.77.10.99", "ip dhcp excluded-address 10.77.10.151 10.77.10.254")
for member, priority in (("r2-active", 130), ("r3-standby", 120), ("r4-backup", 110)):
    example(f"cisco-ios/hsrp/config/{member}.cfg", "track 10 ip sla 10 reachability",
            "standby 10 track 10 decrement 11", f"standby 10 priority {priority}", "standby 10 ip 192.168.4.1")
for router in ("r0", "r3"):
    example(f"cisco-ios/gre-tunnel/config/{router}.cfg", "network 192.0.2.0 0.0.0.3")
for router, here, far in (("r1", 1, 2), ("r3", 2, 1)):
    for design in ("site-to-site-ipsec", "ipsec-over-gre", "route-based"):
        cfg = f"vpn/{design}/config/{router}.cfg"
        example(cfg, "pre-shared-key <LAB_PAIR_SECRET>", f"identity local address 10.1.{here}.1",
                f"ip route 10.1.{far}.1 255.255.255.255 10.1.{here}.2")
        if design == "site-to-site-ipsec":
            example(cfg, f"permit ip 192.168.{here}.0 0.0.0.255 192.168.{far}.0 0.0.0.255",
                    "crypto map LAB-MAP", f"ip route 192.168.{far}.0 255.255.255.0 10.1.{here}.2")
        else:
            example(cfg, "tunnel mode gre ip" if design == "ipsec-over-gre" else "tunnel mode ipsec ipv4",
                    f"tunnel destination 10.1.{far}.1", "tunnel protection ipsec profile LAB-PROFILE",
                    f"ip route 192.168.{far}.0 255.255.255.0 192.0.2.{far}")
print(f"PASS networking book order, address plan, {len(configs)} example links and selected lab settings")

