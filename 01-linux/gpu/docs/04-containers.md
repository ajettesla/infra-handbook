# Expose a GPU to one container

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

Start with a working host driver and a disposable Docker host. The NVIDIA Container Toolkit supplies device and library access to a container. CDI [container device interface] describes the devices a compatible runtime can request. A tool version check only confirms installation. Install the vendor's supported toolkit through a verified repository and use the exact instructions for the active runtime.

Back up any existing daemon.json and record services using Docker. Restarting Docker can interrupt workloads. For this example use a rootful test daemon and an approved locally cached image identified by its digest.

## Lab

```bash
nvidia-smi -L
nvidia-ctk --version
docker info --format '{{.DefaultRuntime}}'
sudo nvidia-ctk runtime configure --runtime=docker
sudo systemctl restart docker
nvidia-ctk cdi list
docker run --rm --pull=never "${LAB_IMAGE:?set an approved Ubuntu image}" sh -c 'ls /dev/nvidia*'
docker run --rm --pull=never --gpus '"device=0"' "$LAB_IMAGE" nvidia-smi -L
```

## Read the result and recover

For a plain image the first run normally finds no NVIDIA devices. Compare the second run's GPU identity with the host. If injection fails inspect `journalctl -u docker`, runtime registration, CDI specs where used and device permissions. With containerd or Podman use their own configuration path. Avoid mounting all host devices or using privileged mode as a fix.

Restore the recorded Docker configuration after stopping test workloads and restart during the lab window. Remove only files created by the exercise and repeat the CPU-only check.

## Reference

[Technical documentation](https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/latest/install-guide.html)

[Linux index](../../overview/docs/00-index.md) · [Separate driver, runtime and compiler](03-runtime.md) · [Measure local model memory and speed](05-inference.md)
