# Identify the GPU and the active driver

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

A GPU [graphics processor] can drive the display, run computation or both. Hybrid laptops may use an integrated device for the desktop and a separate GPU for demanding work. A guest often sees a virtual graphics device while the physical GPU belongs to the host. Identify the hardware in the same environment that will run the workload.

## Lab

```bash
uname -r
systemd-detect-virt
lspci -nnk | grep -A4 -Ei 'VGA|3D controller|Display controller'
ls -l /dev/dri
lsmod | grep -E 'nvidia|nouveau|amdgpu|i915|xe'
mokutil --sb-state
sudo journalctl -k -b | grep -Ei 'drm|firmware|nvidia|amdgpu|i915' | tail -25
```

## Read the result and recover

Separate Kernel driver in use from Kernel modules, which lists possible drivers. Check firmware messages, Secure Boot state, running kernel and laptop power profile. A device visible on the host but absent inside a VM needs a virtualization decision before guest drivers. If only virtual display hardware exists, record the hardware labs as pending. For AMD or Intel follow the supported distribution graphics stack and vendor compute compatibility matrix. Continue with the NVIDIA exercises only on matching hardware.

## Reference

[Technical documentation](https://ubuntu.com/server/docs/how-to/graphics/install-nvidia-drivers/)

[Linux index](../../overview/docs/00-index.md) · [Install a supported Ubuntu driver and plan recovery](02-driver.md)
