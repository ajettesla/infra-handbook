# 02 Windows internals

[← 01 Installation and Windows basics](../01-basics/README.md) · [All chapters](../README.md) · [03 PowerShell →](../03-powershell/README.md)

**Start here:** [Boot and performance](../internals/docs/internals-complete.md)

## Read in order

1. [02 — Windows internals: boot, processes and performance](../internals/docs/internals-complete.md): NT architecture, system calls, boot, BCD, file handles, process/thread lifecycle, counters and restart evidence.
2. [02.01 — Drivers, kernel diagnostics and memory](../internals/docs/kernel-drivers-memory.md): driver stacks/IRPs, PnPUtil, virtual address translation, reserve/commit, memory tools, ETW/WPR/WPA and WinDbg.

The labs build on one another: first understand the ordinary file open and process, then use device, memory and trace evidence to investigate what occurs beneath them. Both lessons have completed a writing-depth pass; live Windows validation remains pending.

**Continue:** [03 PowerShell](../03-powershell/README.md) — learn the command and automation language used by subsequent chapters.

## Source folder

[internals/](../internals/) — original lesson, script and configuration paths remain in place so existing links and automation keep working.
