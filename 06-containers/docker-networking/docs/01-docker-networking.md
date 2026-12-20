# Docker Networking — Bridge, veth and macvlan

> **Status:** imported (draft — source notes are incomplete) · **Source:** Google Docs — "Untitled document" · **Last tested:** — · **Applies to:** Docker on Linux and Windows
> **Files:** `06-containers/docker-networking/scripts/docker-networking-lab.sh`

## Goal

Understand how Docker gives containers network connectivity by default: the `docker0` bridge, the virtual Ethernet (`veth`) pair created per container, and the alternatives `macvlan` / `ipvlan`.

## Prerequisites

- Docker installed (`docker --version`)
- Linux host with `iproute2` (`ip` command) or Windows host with PowerShell

## Steps

### 1. Look at the default bridge on the host

On Linux:

```bash
ip addr show
```

On Windows:

```powershell
ipconfig /all
Get-NetAdapter
```

You will see a `docker0` interface with an address in `172.17.0.1/16`. That is Docker's default bridge network; containers attach to it unless you choose another network.

### 2. Inspect a container's network

```bash
docker network ls
docker network inspect bridge
docker run -d --name demo nginx
docker inspect demo | grep -A5 '"Networks"'
```

Each running container gets an address from the bridge subnet (`172.17.0.0/16`), visible in the inspect output as well as in `ip addr show` on the host.

### 3. Understand the veth pair

For every running container Docker creates a virtual Ethernet pair (`veth`):

- one end is attached to the Docker bridge on the host (`docker0`),
- the other end lives inside the container's network namespace (seen as `eth0` inside).

So the host shows one extra virtual adapter per running container.

### 4. Docker network types to know

The source lists these network types (only bridge is covered in depth there; the rest are planned for expansion):

| Driver | What it does |
|---|---|
| `bridge` | Default; containers share a host bridge with NAT to the outside |
| `host` | Container uses the host's network stack directly |
| `none` | No networking except loopback |
| `overlay` | Multi-host networking for Swarm/overlay clusters |
| `macvlan` | Container gets its own MAC address on the physical network |
| `ipvlan` | Like macvlan but shares the host MAC at L2/L3 |

`macvlan` can be combined with VLAN tagging (`macvlan` + `802.1q` sub-interface) so containers appear as separate hosts on a specific VLAN.

Example — create a macvlan network bound to a parent interface:

```bash
docker network create -d macvlan \
  --subnet=192.168.1.0/24 \
  --gateway=192.168.1.1 \
  -o parent=eth0 \
  macnet
```

## Verify

```bash
docker network ls
docker inspect demo --format '{{json .NetworkSettings.Networks}}'
ip link show type veth
```

- `docker0` exists with `172.17.0.1/16`.
- Running N containers shows N veth interfaces on the host.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| `docker0` missing | Docker daemon not running / different network backend | `systemctl status docker`, `docker network ls` |
| Container has no internet | Bridge disabled or iptables/NAT issue | Check `docker network inspect bridge`, host forwarding |
| macvlan container can't reach host | macvlan cannot talk to the parent host interface directly | Add a macvlan shim interface on the host if needed |

## References

- Docker: [Networking overview](https://docs.docker.com/network/)
- Related: [Containers section index](../../overview/docs/00-index.md), [Kubernetes networking](../../../04-kubernetes/networking/docs/06-networking.md)
