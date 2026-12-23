# Windows Collection

**Status:** draft · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Confirm source access and subscription health, then compare local and forwarded fields. Use one selected route per copy and measure delay, duplicates and field loss.

## Windows Event Forwarding

### 1. Forward Windows events to a collector

```powershell
# Create a subscription on the collector
$subscription = New-EventSub -Name 'Lab-Subscription' -SubscriptionType 'Classic' -EventSource 'CL01' -Force

# Configure the source
Set-EventLog -Force

# Verify subscription health
Get-EventSub | Select-Object Name, State, SubscriptionType, EventSource
```

### 2. Compare source and forwarded fields

```powershell
# Source: Read event locally
$filter = @{LogName='Security'; StartTime=(Get-Date).AddHours(-1)}
$localEvent = @(Get-WinEvent -FilterHashtable $filter -MaxEvents 1) | ForEach-Object { ConvertFrom-AuditXml -Document $_.ToXml() }

# Collector: Read the same event from forwarded copy
$filter = @{LogName='ForwardedEvents'; StartTime=(Get-Date).AddHours(-1)}
$forwardedEvents = @(Get-WinEvent -FilterHashtable $filter -MaxEvents 1)
if ($forwardedEvents.Count -eq 0) { throw 'No forwarded events received' }
$forwardedEvent = $forwardedEvents[0] | ForEach-Object { ConvertFrom-AuditXml -Document $_.ToXml() }

# Compare fields
Write-Host "Local Actor: $($localEvent.Actor)"
Write-Host "Forwarded Actor: $($forwardedEvent.Actor)"
Write-Host "Match: $($localEvent.Actor -eq $forwardedEvent.Actor)"
```

### 3. Collection checks

```powershell
# Check subscription status
Get-EventSub | Select-Object Name, State, SubscriptionType, EventSource

# Check collector health
Get-EventLog -LogName 'Windows Event Collector' -ErrorAction Stop | Select-Object EntryType, Message, TimeGenerated
```

## Bindplane and Splunk

### 3.1 Read events and files with Bindplane

```powershell
# Use Bindplane API or UI to read events
# This is typically done through the Bindplane web interface or API
# See [Bindplane documentation](https://docs.bindplane.com) for details
```

### 3.2 Configure one Splunk forwarder input

```powershell
# Configure Splunk forwarder to collect Windows forward events
# This typically involves configuring inputs.conf on the forwarder
# See [Splunk documentation](https://docs.splunk.com) for details
```

### 3.3 Delivery tests

```powershell
# Prove delivery from source to detection
# 1. Source: Enable audit and verify event appears in Security log
# 2. Forward: Configure WEF subscription and verify event appears in collector
# 3. Parse: Use ConvertFrom-AuditXml to extract fields
# 4. Compare: Verify expected fields are present in both local and forwarded copies

# Negative test: Verify that a deliberately missing event is not flagged
# by checking that the collector only checks the fields it receives
```

## Google SecOps

### 4.1 Check the Google SecOps parser

```powershell
# Compare raw XML and the parsed actor, target, product event type and event timestamp
# This is typically done in the Google SecOps (formerly Chronicle) UI or
# using the SecOps parser tools

# Raw event example
$filter = @{LogName='Security'; Id=4624; StartTime=(Get-Date).AddHours(-1)}
$rawEvent = @(Get-WinEvent -FilterHashtable $filter -MaxEvents 1)

# Parse the event for SecOps
$parsed = $rawEvent | ForEach-Object { 
    # Parse using SecOps parser or ConvertFrom-AuditXml
    [pscustomobject]@{
        Actor = '$(--extract actor--)'
        Target = '$(--extract target--)'
        Product = 'Windows'
        EventType = 'Sign-in'
        Timestamp = $_.TimeCreated
    }
}
```

### 4.2 Collection checks for Google SecOps

```powershell
# Compare raw XML and the parsed fields
# Ensure the following fields are present in the forwarded copy:
# - actor: the account or service that triggered the event
# - target: the account or resource affected by the event
# - product_event_type: the type of event (e.g., sign-in, process creation)
# - event_timestamp: the time the event was generated

# Known exceptions: some event fields may be missing or renamed depending
# on the Windows version and audit policy configuration
```

## Sources and next steps

- [Collection checks](../../collection/docs/18-collection-quality.md] · [Windows course map](../../overview/docs/01-course-map.md] · [Windows logging book](../../logging/docs/README.md]
