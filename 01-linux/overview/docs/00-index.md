# Linux

Use one Ubuntu Server VM and one RHEL-family VM. Give each a console, a test disk and a separate private interface. Take a snapshot [saved VM state] before changes. Keep your management path separate. Commands use Bash. Use sudo only for the named host changes. Paths beginning with `01-linux/` are relative to this repository.

Record `cat /etc/os-release`, `uname -r`, local time, affected interfaces, old settings and the expected observation before each exercise. Capture the actual result, the first failure and a second reading after cleanup. On a VM without a GPU, stop at hardware discovery.

## Guides

Start in order or jump to [packages](#packages-and-repositories), [access controls and logs](#access-policy-and-logs), [networking](#networking-and-gns3) or [hardware](#gpu-virtualization-and-performance).

## Core administration

- [Start from a clean Linux installation](../../basics/docs/01-first-login.md)
- [Trace firmware, boot and recovery](../../boot/docs/01-startup.md)
- [Create accounts and test group access](../../accounts/docs/01-identities.md)
- [Predict access from paths, modes and ACLs](../../files/docs/01-permissions.md)
- [Follow processes, threads and open files](../../processes/docs/01-processes.md)
- [Diagnose a failed unit and test an override](../../systemd/docs/06-recovery.md)
- [Run a locked report on a schedule](../../automation/docs/01-timers.md)
- [Plan storage growth and prove a restore](../../storage/docs/04-recovery.md)
- [Follow device discovery and test a kernel setting](../../kernel/docs/01-devices.md)
- [Storage and LVM](../../storage/docs/03-storage-and-lvm.md)
- [systemd fundamentals](../../systemd/docs/05-systemd.md)

## Packages and repositories

- [Trace a package from source to running service](../../packages/docs/01-lifecycle.md)
- [Manage Ubuntu and Debian with APT and dpkg](../../packages/docs/02-apt.md)
- [Manage RHEL-family software with DNF and RPM](../../packages/docs/03-dnf.md)
- [Add and remove a scoped third-party source](../../packages/docs/04-trust.md)
- [Build signed local APT and RPM repositories](../../packages/docs/05-offline.md)
- [Compare package ownership and isolation](../../packages/docs/06-ecosystems.md)

## Access, policy and logs

- [Follow an access decision through the kernel](../../security/docs/01-access.md)
- [Read SELinux mode, domains and file labels](../../selinux/docs/01-context.md)
- [Serve a custom path with a persistent label](../../selinux/docs/02-labels.md)
- [Review ports, booleans and container labels](../../selinux/docs/03-policy.md)
- [Investigate a denial from request to recovery](../../selinux/docs/04-denials.md)
- [Read and adjust an AppArmor profile](../../apparmor/docs/01-profiles.md)
- [Protect administrative access and test a second session](../../security/docs/02-host.md)
- [Collect Linux evidence across boots](../../logging/docs/01-journal.md)
- [Match source evidence to the SIEM](../../logging/docs/02-collection.md)

## Networking and GNS3

- [N01 · Identify the interface and its owner](../../networking/docs/01-links.md)
- [N02 · Address a private link and inspect neighbors](../../networking/docs/02-addresses.md)
- [N03 · Persist a network and recover safely](../../networking/docs/03-persistence.md)
- [N04 · Predict the next hop and return path](../../networking/docs/04-routes.md)
- [N05 · Connect two network namespaces](../../networking/docs/05-namespaces.md)
- [N06 · Build and break a software bridge](../../networking/docs/06-bridges.md)
- [N07 · Compare TUN, TAP and veth](../../networking/docs/07-tun-tap.md)
- [N08 · Compare VLANs, bonds and routing domains](../../networking/docs/08-links.md)
- [N09 · Forward and translate only the lab networks](../../networking/docs/09-nat.md)
- [N10 · Serve a lease with Kea DHCPv4](../../networking/docs/10-dhcp.md)
- [N11 · Trace a DNS request from an application](../../networking/docs/11-resolver.md)
- [N12 · Build forward and reverse BIND zones](../../networking/docs/12-bind.md)
- [N13 · Carry IP across an isolated GRE tunnel](../../networking/docs/13-tunnels.md)
- [N14 · Choose a route by source address](../../networking/docs/14-policy.md)
- [N15 · Find the first failing layer](../../networking/docs/15-diagnostics.md)
- [N16 · Measure gateway failover and connection state](../../networking/docs/16-ha.md)
- [N17 · Connect a GNS3 router through a Linux gateway](../../networking/docs/17-gns3.md)

## GPU, virtualization and performance

- [Identify the GPU and the active driver](../../gpu/docs/01-discovery.md)
- [Install a supported Ubuntu driver and plan recovery](../../gpu/docs/02-driver.md)
- [Separate driver, runtime and compiler](../../gpu/docs/03-runtime.md)
- [Expose a GPU to one container](../../gpu/docs/04-containers.md)
- [Measure local model memory and speed](../../gpu/docs/05-inference.md)
- [Build a KVM lab and recover a guest](../../virtualization/docs/01-kvm.md)
- [Assess whether direct GPU assignment is safe](../../virtualization/docs/02-passthrough.md)
- [Locate a bottleneck before tuning](../../performance/docs/01-baselines.md)

## Files in this category

| Lab | Files |
|---|---|
| Storage | [LVM helpers](https://github.com/ajettesla/infra-handbook/tree/main/01-linux/storage/scripts) |
| systemd | [Units](https://github.com/ajettesla/infra-handbook/tree/main/01-linux/systemd/config) and [report timer](https://github.com/ajettesla/infra-handbook/tree/main/01-linux/automation/config) |
| APT and DNF | [Repository templates](https://github.com/ajettesla/infra-handbook/tree/main/01-linux/packages/config) |
| SELinux | [Local web sample](https://github.com/ajettesla/infra-handbook/blob/main/01-linux/selinux/config/handbook.conf) |
| Networking | [Router, DNS, DHCP and firewall files](https://github.com/ajettesla/infra-handbook/tree/main/01-linux/networking/config) and [isolated bridge script](https://github.com/ajettesla/infra-handbook/blob/main/01-linux/networking/scripts/bridge-lab.sh) |

## Lab report

Keep a private copy of this table for each system. Do not commit raw host or identity data.

| Record | Fill in during your lab |
|---|---|
| Target | Distribution, kernel, tool versions, VM or hardware and required permissions |
| Baseline | UTC start, network topology, the original setting and recovery path |
| Expected | Exact command, expected response and source log |
| Observed | Exit code, timestamp and redacted log fields |
| Failure | One controlled change, first failing layer and supporting evidence |
| Recovery | Reversal steps, actual retest and comparison with the baseline |

## Related

[Ansible](../../../05-infrastructure-automation/ansible/docs/00-index.md) · [Windows](../../../02-windows/overview/docs/overview-complete.md) · [Security monitoring](../../../08-security/siem/docs/00-index.md)
