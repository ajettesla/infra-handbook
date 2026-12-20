# Measure local model memory and speed

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

Use an authorized local model, a compatible llama.cpp build and a machine with adequate memory. VRAM [GPU memory] holds model layers, buffers and often the attention cache. Approximate raw weights as parameter count times bits per weight divided by eight. Quantization [lower precision storage] also has metadata overhead. Context length, batch size and concurrent requests can increase memory beyond the file size.

## Lab

```bash
llama-bench --help
free -h
nvidia-smi --query-gpu=temperature.gpu,power.draw,utilization.gpu,memory.used --format=csv
# Confirm these flags against the local version first
llama-bench -m "${MODEL:?path to a local GGUF model}" -p 256 -n 64 -r 3 -ngl 0
llama-bench -m "$MODEL" -p 256 -n 64 -r 3 -ngl 4
```

## Read the result and recover

Compare prompt processing and generation separately. Record build, model hash, CPU threads, power mode, context, GPU layers, peak RAM, peak VRAM, temperature, power and tokens per second. Sample during the run with `nvidia-smi -l 1` in another terminal. Use identical inputs and compare medians across repetitions. Warm caches and thermal throttling can distort a single result.

Increase offloaded layers gradually only with memory headroom. For allocation failure reduce batch size, context or GPU layers one at a time. Verify memory returns to baseline after exiting. Do not change laptop power or thermal limits for this lab.

## Reference

[Technical documentation](https://github.com/ggml-org/llama.cpp/tree/master/tools/llama-bench)

[Linux index](../../overview/docs/00-index.md) · [Expose a GPU to one container](04-containers.md) · [Build a KVM lab and recover a guest](../../virtualization/docs/01-kvm.md)
