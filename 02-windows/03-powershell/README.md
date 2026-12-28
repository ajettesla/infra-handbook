# 03 PowerShell

[← 02 Windows internals](../02-internals/README.md) · [All chapters](../README.md) · [04 Accounts and permissions →](../04-accounts/README.md)

## Read in order

Read the [complete PowerShell and Windows terminal administration book](../powershell/docs/powershell-complete.md) from Part 1 to Part 16. The beginner guide, language and engine, command reference and terminal administration are now one file; there is no second core reading path.

- [Parts 1–5: terminal, language, pipeline, files, regex and scripting](../powershell/docs/powershell-complete.md#part-1-terminal-shell-engine-and-command-discovery)
- [Parts 6–11: accounts, processes, services, disks, networking, logs and packages](../powershell/docs/powershell-complete.md#part-6-permissions-ownership-users-and-groups)
- [Parts 12–16: automation, remoting, security, role commands and investigation](../powershell/docs/powershell-complete.md#part-12-automation-scheduled-execution-and-reliable-reports)

## Advanced implementation projects

These projects extend the same execution model. Read the theory now; run the labs only after their prerequisites are satisfied.

| Lesson | Prerequisite and purpose |
|---|---|
| [03.01 DSC](../powershell/docs/dsc.md) | Desired state, resources, MOF, LCM, drift and modern DSC; classic lab on an unmanaged Windows PowerShell 5.1 VM, after understanding services and configuration |
| [03.02 JEA](../powershell/docs/jea.md) | Approved domain-member test VM; first learn [accounts](../04-accounts/README.md), [Active Directory](../10-active-directory/README.md) and [remote management](../14-remote-management/README.md). Restricted endpoint, role capabilities, run-as rights and transcript verification |
| [03.03 Runspaces](../powershell/docs/runspaces.md) | After engine/pipeline/objects study; process and thread jobs, reusable pool, async invocations, results and cleanup |

## Completion and continuation

- The complete core book and three advanced projects have received a writing-depth pass with Microsoft references, bounded exercises and Mermaid diagrams. Live Windows examples, engine parsing/tests and advanced role projects still require Windows validation.
- [Local command inventory](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/powershell/scripts/Get-CommandInventory.ps1) can include declared syntax with -IncludeSyntax; run only in a trusted lab session. [Book test script](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/powershell/scripts/Test-PowerShellBook.ps1) checks four document names, parses ordinary examples and tests a subset of functions; DSC parsing is opt-in on a compatible Windows PowerShell 5.1 host.
- Continue with [04 Accounts and permissions](../04-accounts/README.md) to understand what identity and rights the automation actually uses.

## Source folder

[powershell/](../powershell/) — the main book and advanced project paths remain stable; the three former companion files have been merged and course links updated.
