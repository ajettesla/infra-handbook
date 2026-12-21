# Record process creation and arguments

**How-to** · Intermediate · Server 2022 and Windows 11  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

A process can appear in Security without its arguments. Test these two results separately.

## Prerequisites

Use a dedicated Windows 11 or Server 2022 lab computer with Security read access.

Record the [starting settings](01-log-types.md) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

## Steps

### 1. Choose the computer that runs the process

Under **Advanced Audit Policy Configuration → Audit Policies → Detailed Tracking → Audit Process Creation**, select Success. Use [domain policy](group-policy.md) or the [standalone procedure](local-policy.md). Keep the original flags. Process Termination is a separate setting for 4689.

### 2. Test the event before filtering for arguments

Run this in Windows PowerShell on that machine. The input contains no secrets.

```powershell
auditpol.exe /get /subcategory:"Process Creation"
$start = Get-Date
cmd.exe /d /c "echo LAB-PC-042"
Get-WinEvent -FilterHashtable @{LogName='Security';Id=4688;StartTime=$start} -ErrorAction Stop |
    ForEach-Object {
        [xml]$x = $_.ToXml()
        $fields = @{}
        foreach ($node in $x.Event.EventData.Data) {
            $fields[$node.GetAttribute('Name')] = $node.InnerText
        }
        if ($fields.NewProcessName -like '*\cmd.exe') {
            [pscustomobject]@{
                Time = $_.TimeCreated
                User = $fields.SubjectUserName
                RecordId = $_.RecordId
                Image = $fields.NewProcessName
                ProcessId = $fields.NewProcessId
                ArgumentsPresent = [bool]$fields.CommandLine
                TestText = $fields.CommandLine -like '*LAB-PC-042*'
            }
        }
    }
```

Compare the process start time, path and user if several shells appear. The visible echo alone cannot prove logging worked.

### 3. Add the separate field only when needed

!!! warning "Command lines can expose passwords"
    This control affects other processes on the computer too. Review [privacy and access](protect-logs.md) before enabling it. Use a dedicated machine and harmless arguments.

In the computer policy editor open **Administrative Templates → System → Audit Process Creation → Include command line in process creation events**. Record its earlier state. Enable the setting for the lab only. Refresh the computer policy and repeat step 2 with a new process.

```powershell
gpupdate.exe /target:computer
Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System\Audit' -Name ProcessCreationIncludeCmdLine_Enabled
```

A value of 1 is supporting evidence. The newly recorded command line is the proof. For optional exit tracking select **Audit Process Termination → Success**. Compare 4689 ProcessId to 4688 NewProcessId on the same machine within that process lifetime.

## What you should see

| Example | Meaning |
|---|---|
| No row for cmd.exe | Check process creation on this computer and whether your query ran too early |
| 4688, ArgumentsPresent False | Process creation worked. This record lacks arguments |
| 4688, TestText True | The marker survived into the CommandLine field |

## If it goes wrong

Check the Security reader account, applied policy and time window. An older 4688 cannot gain new fields after a policy change.

## Restore and verify

Restore the earlier argument setting and process flags using their original owner. Refresh, start a new shell and compare the result. Protect existing records even after the setting is restored.

## References

[Microsoft process command-line auditing](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/component-updates/command-line-process-auditing) · [4688](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4688)

---

**Next** · [3.7 · PowerShell logging across two shells](07-more-sources.md)
