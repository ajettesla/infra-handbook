# Assess whether direct GPU assignment is safe

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

Device assignment gives a guest control over hardware. An IOMMU [hardware unit controlling device access to memory] groups devices that cannot always be safely separated. VFIO [kernel framework for controlled device assignment] relies on this isolation. A GPU can share its group with audio, USB or other critical functions.

## Lab

```bash
lspci -nnk | grep -A4 -Ei 'VGA|3D controller|Audio'
find /sys/kernel/iommu_groups/ -type l | sort
sudo journalctl -k -b | grep -iE 'DMAR|IOMMU|AMD-Vi'
virsh nodedev-list --cap pci
```

## Read the result and recover

Map every PCI address in the selected group to a function and current driver. Record which device drives the desktop and whether independent display and remote recovery work. Missing groups, a critical controller in the same group or a single display GPU are reasons to stop the exercise at assessment.

On dedicated hardware prepare a host recovery boot entry, documented original driver bindings, a powered-off test guest and an approved assignment plan. Verify host access, guest visibility, GPU reset behavior and restoration of the original bindings after shutdown. This exercise changes no bindings. For a laptop with one display GPU, use [the container exercise](../../gpu/docs/04-containers.md) instead.

## Reference

[Technical documentation](https://docs.kernel.org/driver-api/vfio.html)

[Linux index](../../overview/docs/00-index.md) · [Build a KVM lab and recover a guest](01-kvm.md) · [Locate a bottleneck before tuning](../../performance/docs/01-baselines.md)
