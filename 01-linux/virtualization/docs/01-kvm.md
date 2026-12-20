# Build a KVM lab and recover a guest

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

KVM supplies kernel virtualization. QEMU supplies a virtual machine and devices. libvirt manages guest definitions, storage and networking. virt-manager provides a graphical interface. Use a dedicated non-production host with virtualization enabled. On Ubuntu install qemu-kvm, libvirt-daemon-system, libvirt-clients and virt-manager from the distribution. Treat access to the system daemon as privileged.

## Lab

```bash
virt-host-validate qemu
virsh -c qemu:///system list --all
virsh -c qemu:///system net-list --all
virsh -c qemu:///system pool-list --all
df -h
# Work on a private unmounted image copy from a powered-off guest
qemu-img info --backing-chain "${IMAGE:?path to an offline image copy}"
```

## Read the result and recover

Create a VM in virt-manager using a verified installer, appropriate firmware and a new qcow2 [copy-on-write disk image] disk. Leave CPU, RAM and actual disk headroom for the host. Compare the guest's default libvirt NAT with a second isolated lab switch. A bridge connects Ethernet peers. NAT changes source addresses. Use [the GNS3 project](../../networking/docs/17-gns3.md) for routed labs.

Power off, inspect `virsh domblklist NAME` and `virsh dumpxml NAME`, then back up the complete disk chain, definition, firmware state and any required virtual TPM state securely. A snapshot retains dependencies and cannot replace that backup. Restore to a new isolated guest and compare a known file before retiring any original. Never attach one writable system image to two running guests.

## Reference

[Technical documentation](https://libvirt.org/formatnetwork.html)

[Linux index](../../overview/docs/00-index.md) · [Measure local model memory and speed](../../gpu/docs/05-inference.md) · [Assess whether direct GPU assignment is safe](02-passthrough.md)
