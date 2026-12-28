# 03 PowerShell

[← 02 Windows internals](../02-internals/README.md) · [All chapters](../README.md) · [04 Accounts and permissions →](../04-accounts/README.md)

## Read in order

1. [03 — First command to reliable Windows report](../powershell/docs/powershell-complete.md): use a small story to learn command discovery, objects, decisions, file paths, functions, event records, automation and remote execution.
2. [03.01 — Language and engine architecture](../powershell/docs/language-and-engine.md): study [parameter binding](../powershell/docs/language-and-engine.md#23-parameter-binding-order), expression/argument modes, types and collections, pipeline scheduling, scope, module packaging, streams, providers and jobs.
3. [03.02 — Command reference and automation](../powershell/docs/command-reference.md): study [each core pipeline command](../powershell/docs/command-reference.md#21-object-discovery-and-transformation), [files and providers](../powershell/docs/command-reference.md#24-files-directories-and-provider-paths), [data serialization](../powershell/docs/command-reference.md#25-data-exchange-and-output), local command inventory, then role-specific command families. Use this as a reference as you read later chapters.

4. [03.02.1 — Windows terminal administration for Linux users](../powershell/docs/terminal-administration.md): daily terminal operations, grep and regex, permissions, user/group management, disks, processes, services, sockets, IP configuration, capture, log following and software/package management. Learn these before studying specialized diagnostic tools.

## Advanced implementation projects

These projects extend the same execution model. Read the theory now; run the labs only after their prerequisites are satisfied.

| Lesson | Prerequisite and purpose |
|---|---|
| [03.03 DSC](../powershell/docs/dsc.md) | Desired state, resources, MOF, LCM, drift and modern DSC; classic lab on an unmanaged Windows PowerShell 5.1 VM, after understanding services and configuration |
| [03.04 JEA](../powershell/docs/jea.md) | Approved domain-member test VM; first learn [accounts](../04-accounts/README.md), [Active Directory](../10-active-directory/README.md) and [remote management](../14-remote-management/README.md). Restricted endpoint, role capabilities, run-as rights and transcript verification |
| [03.05 Runspaces](../powershell/docs/runspaces.md) | After engine/pipeline/objects study; process and thread jobs, reusable pool, async invocations, results and cleanup |

## Completion and continuation

- All seven lessons have received a writing-depth pass with Microsoft references, bounded exercises and Mermaid diagrams. Live Windows examples, engine parsing/tests and advanced role projects still require Windows validation.
- [Local command inventory](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/powershell/scripts/Get-CommandInventory.ps1) can include declared syntax with -IncludeSyntax; run only in a trusted lab session. [Book test script](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/powershell/scripts/Test-PowerShellBook.ps1) checks seven document names, parses ordinary examples and tests a subset of functions; DSC parsing is opt-in on a compatible Windows PowerShell 5.1 host.
- Continue with [04 Accounts and permissions](../04-accounts/README.md) to understand what identity and rights the automation actually uses.

## Source folder

[powershell/](../powershell/) — original lesson, script and configuration paths remain in place so existing links and automation keep working.
