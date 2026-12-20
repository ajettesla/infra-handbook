# Install a supported Ubuntu driver and plan recovery

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

On an Ubuntu machine with a supported NVIDIA GPU, keep a console, a known-good boot entry, a backup and a record of current packages. Verify that the distribution supports the device and kernel. Use one package source. Mixing a standalone vendor installer with packaged modules makes updates difficult to reverse.

## Lab

```bash
ubuntu-drivers devices
ubuntu-drivers list
uname -r
apt-cache policy "linux-headers-$(uname -r)"
dpkg-query -W 'nvidia-*' | head
# After reviewing the recommended desktop driver on a disposable host
sudo ubuntu-drivers install
# Reboot through the console, then verify the running kernel
uname -r
nvidia-smi
modinfo -F signer nvidia
sudo journalctl -k -b | grep -iE 'nvidia|verification|key was rejected'
```

## Read the result and recover

The server compute path may use `ubuntu-drivers list --gpgpu` and `sudo ubuntu-drivers install --gpgpu`. Choose the supported path for the machine. Follow the distribution's enrollment prompts for a machine owner key when needed. DKMS [automatic module rebuilds after kernel updates] needs matching headers for locally built modules. Precompiled distribution modules may have no DKMS entry.

If the driver fails, compare `dkms status` when applicable, module signature, kernel log and installed package versions. A library mismatch after upgrading may require a planned reboot. Use the previous working kernel from GRUB to recover a broken display. Restore known packages using the recorded transaction or VM backup. Keep Secure Boot protections intact.

## Reference

[Technical documentation](https://ubuntu.com/server/docs/how-to/graphics/install-nvidia-drivers/)

[Linux index](../../overview/docs/00-index.md) · [Identify the GPU and the active driver](01-discovery.md) · [Separate driver, runtime and compiler](03-runtime.md)
