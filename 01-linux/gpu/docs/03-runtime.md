# Separate driver, runtime and compiler

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

The kernel driver manages the device. Management tools query the driver. The CUDA driver supports a range of runtime versions. The toolkit adds development tools such as nvcc. An application can bundle its own runtime libraries. The CUDA version displayed by nvidia-smi describes driver capability. It does not inventory installed compilers.

## Lab

```bash
nvidia-smi --query-gpu=name,driver_version,memory.total,memory.used --format=csv
command -v nvcc && nvcc --version
printf 'Visible device filter %s\n' "${CUDA_VISIBLE_DEVICES-unset}"
nvidia-smi --query-compute-apps=pid,used_memory --format=csv
# Optional, inside an existing PyTorch environment
python3 -c 'import torch; print(torch.__version__, torch.version.cuda, torch.cuda.is_available())'
```

## Read the result and recover

Compare an idle reading with a small approved workload. If the driver sees a device but the framework reports false, inspect the selected interpreter, CPU-only build, runtime compatibility, device filter and permissions. An absent compiler matters for building CUDA code. A prebuilt application may still work. Check several samples because short jobs can finish between readings. Exit the test environment to restore normal visibility.

## Reference

[Technical documentation](https://docs.nvidia.com/cuda/cuda-installation-guide-linux/)

[Linux index](../../overview/docs/00-index.md) · [Install a supported Ubuntu driver and plan recovery](02-driver.md) · [Expose a GPU to one container](04-containers.md)
