# 05 Windows services

[← 04 Accounts and permissions](../04-accounts/README.md) · [All chapters](../README.md) · [06 Task Scheduler →](../06-scheduled-tasks/README.md)

**Start here:** [Windows services book](../services/docs/services-complete.md)

## Reading order inside the book

Read the integrated book from Part 1. The review of real OS services is read-only. Build the synthetic local service before changing any of its settings.

| Parts | Topic |
|---|---|
| [1–3](../services/docs/services-complete.md#1-service-architecture) | SCM/API architecture, native/PowerShell/CIM queries, status and startup |
| [4–5](../services/docs/services-complete.md#4-processes-hosts-and-execution-boundaries) | Own/shared processes, PID/socket inspection, accounts, service SID and ACL |
| [6–7](../services/docs/services-complete.md#6-build-a-real-service) | Build, register, start, verify and control the synthetic service |
| [8](../services/docs/services-complete.md#8-dependencies-triggers-and-recovery) | Required/dependent services, trigger start and recovery |
| [9–10](../services/docs/services-complete.md#9-logging-and-monitoring) | Events, application text logs, rotation and admin automation |
| [11–12](../services/docs/services-complete.md#11-security-review-and-troubleshooting) | Defensive review, failures, exact teardown and next chapter |

One main book; no extra foundation files. Optional installation auditing must be considered before Part 7.1. Live Windows validation pending.

## Source folder

[services/](../services/) — original lesson, script and configuration paths remain in place so existing links and automation keep working.
