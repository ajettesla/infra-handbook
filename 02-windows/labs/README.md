# Windows Labs

**Status:** draft · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Provide lab setup scripts, configurations and results tracking for the Windows handbook exercises.

## Lab Results Sheet

Keep the [lab results sheet](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/labs/config/windows-lab-results.csv) in a private folder. All rows start as untested.

| Stage | Record in the private worksheet |
|---|---|
| Understand | Purpose, components and machine roles. Draw the request path with service names, ports and trust boundaries [where access rules change] |
| Prepare | Build, edition, installed features, required rights and original state. Choose the setting owner, local or domain. Record the command or console path and how to undo it |
| Prove access | Identify who verified the identity, who granted access and which permission applied. Use a disposable account with the minimum rights |
| Observe | Identify channel or file, provider, ID, version, time, relevant fields, default state and extra audit settings. Include any object rule or service switch |
| Protect and test | Choose a risk, protective setting, permitted action and a similar action that should not match. Record the observed difference and how much data it produced |
| Collect and detect | Compare source, forwarded and parsed copies, timing and event counts. Save the query, expected fields, actual positive and negative results and known exceptions |
| Investigate and close | Explain what the data proves, competing explanations and where a missing event first disappears. Restore temporary settings, repeat the health check and record unresolved gaps |

## Lab Configuration

### 1. Windows lab plan

This handbook uses the [Windows lab plan](../../labs/docs/20-enterprise-network.md) for virtual machine setup. Keep the lab separate from the home or office network.

| Computer | Address | Job | When required |
|---|---|---|---|
| R1 | `10.10.10.1` | Router to other lab networks | Only when routing exists |
| DC01 | `10.10.10.10` | Domain controller [server holding directory accounts] and DNS [name service] | Part 4 |
| DC02 | `10.10.10.11` | Optional second directory and name server | After DC01 works |
| DHCP01 | `10.10.10.12` | DHCP [service lending addresses and settings] | Part 5 |
| FS01 | `10.10.10.20` | Server sharing Reports | Part 6 |
| CL01 | `10.10.10.90` by hand, later `.100–.180` by lease | Windows 11 Pro workstation | Any client exercise |
| CL02 | Later on a second network | Test the routed path | Optional |

### 2. Create a private switch on Hyper-V

```powershell
# In Hyper-V Manager open Virtual Switch Manager. Inspect existing switches. Check that the new name is unused.
New-VMSwitch -Name 'Book-LAN' -SwitchType Private

# Attach lab guests to the new switch
Get-VMNetworkAdapter -VMName DC01,CL01 |
    Select-Object VMName, Name, SwitchName, MacAddress, Status
```

### 3. Lab cleanup

```powershell
# Remove the test switch when no longer needed
Get-VMSwitch -Name 'Book-LAN' | Remove-VMSwitch -Confirm:$false -ErrorAction Stop
```

### 4. Lab results tracking

Track progress on each exercise using the lab results sheet. Mark each stage as complete, partial, or untried.

```powershell
# Example: Mark an exercise as complete
$resultsCsv = 'C:\Lab\results\windows-lab-results.csv'
Import-Csv $resultsCsv | ForEach-Object {
    if ($_.Module -eq '01-server-basics') {
        $_.Stage = 'Complete'
        $_.LastTested = (Get-Date).ToString('yyyy-MM-dd')
    }
}
$resultsCsv | Export-Csv -NoTypeInformation -Encoding UTF8
```

## Sources and next steps

- [Windows course map](../../overview/docs/01-course-map.md] · [Windows logging book](../../logging/docs/README.md]
