# Read-only security posture snapshot. No policy modifications, raw event messages or credentials.
[CmdletBinding()]
param(
    [ValidateRange(1,168)][int]$Hours = 24,
    [ValidateRange(1,200)][int]$MaxEventsPerChannel = 30
)
$ErrorActionPreference = 'Stop'
$start = (Get-Date).AddHours(-$Hours)

function Read-HBSection {
    param([string]$Name, [string[]]$Commands, [scriptblock]$Query)
    foreach ($cmd in $Commands) {
        if (-not (Get-Command -Name $cmd -ErrorAction SilentlyContinue)) {
            return [pscustomobject]@{Name=$Name;Status='Unavailable';Count=0;Truncated=$false;Data=@();ErrorCategory='CommandMissing'}
        }
    }
    try {
        $data = @(& $Query)
        [pscustomobject]@{Name=$Name;Status='OK';Count=$data.Count;Truncated=$false;Data=$data;ErrorCategory=$null}
    } catch {
        [pscustomobject]@{Name=$Name;Status='QueryFailed';Count=0;Truncated=$false;Data=@();ErrorCategory=[string]$_.CategoryInfo.Category}
    }
}

function Read-HBEvents {
    param([string]$Channel,[int[]]$Ids,[string]$Provider)
    try {
        $log = Get-WinEvent -ListLog $Channel
        if (-not $log.IsEnabled) {
            return [pscustomobject]@{Name=$Channel;Status='Unavailable';Count=0;Truncated=$false;Data=@();ErrorCategory='ChannelDisabled'}
        }
        $filter = @{LogName=$Channel;StartTime=$start;Id=$Ids}
        if ($Provider) { $filter.ProviderName = $Provider }
        $events = @(Get-WinEvent -FilterHashtable $filter -MaxEvents ($MaxEventsPerChannel+1))
        $data = @($events | Select-Object -First $MaxEventsPerChannel |
            Select-Object @{Name='TimeUtc';Expression={$_.TimeCreated.ToUniversalTime().ToString('o')}},
                Id,ProviderName,LogName,RecordId,LevelDisplayName)
        [pscustomobject]@{Name=$Channel;Status='OK';Count=$data.Count;Truncated=($events.Count -gt $MaxEventsPerChannel);Data=$data;ErrorCategory=$null}
    } catch {
        $status = 'QueryFailed'
        if ($_.FullyQualifiedErrorId -like 'NoMatchingEventsFound*') { $status = 'NoEvents' }
        elseif ($_.FullyQualifiedErrorId -like 'NoMatchingLogsFound*') { $status = 'Unavailable' }
        [pscustomobject]@{Name=$Channel;Status=$status;Count=0;Truncated=$false;Data=@();ErrorCategory=[string]$_.CategoryInfo.Category}
    }
}

$sections = @(
    Read-HBSection -Name 'DefenderRuntime' -Commands 'Get-MpComputerStatus' -Query {
        Get-MpComputerStatus | Select-Object AMRunningMode,AMServiceEnabled,AntivirusEnabled,
            RealTimeProtectionEnabled,BehaviorMonitorEnabled,IsTamperProtected,AntivirusSignatureLastUpdated,AntivirusSignatureVersion,
            AMEngineVersion,AMProductVersion
    }
    Read-HBSection -Name 'DefenderPolicy' -Commands 'Get-MpPreference' -Query {
        Get-MpPreference | Select-Object AttackSurfaceReductionRules_Ids,AttackSurfaceReductionRules_Actions,
            EnableControlledFolderAccess,EnableNetworkProtection,DisableRealtimeMonitoring
    }
    Read-HBSection -Name 'FirewallProfiles' -Commands 'Get-NetFirewallProfile' -Query {
        Get-NetFirewallProfile -PolicyStore ActiveStore | Select-Object Name,Enabled,DefaultInboundAction,
            DefaultOutboundAction,AllowLocalFirewallRules,LogAllowed,LogBlocked,LogMaxSizeKilobytes
    }
    Read-HBSection -Name 'DeviceGuard' -Commands 'Get-CimInstance' -Query {
        Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard |
            Select-Object VirtualizationBasedSecurityStatus,SecurityServicesConfigured,SecurityServicesRunning,
                AvailableSecurityProperties,RequiredSecurityProperties
    }
    Read-HBSection -Name 'TPM' -Commands 'Get-Tpm' -Query {
        Get-Tpm | Select-Object TpmPresent,TpmReady,TpmEnabled
    }
    Read-HBSection -Name 'SecureBoot' -Commands 'Confirm-SecureBootUEFI' -Query {
        [pscustomobject]@{Enabled=(Confirm-SecureBootUEFI)}
    }
    Read-HBSection -Name 'BitLocker' -Commands 'Get-BitLockerVolume' -Query {
        Get-BitLockerVolume | Select-Object MountPoint,VolumeType,VolumeStatus,ProtectionStatus,
            EncryptionPercentage,EncryptionMethod,LockStatus
    }
    Read-HBSection -Name 'SMBServer' -Commands 'Get-SmbServerConfiguration' -Query {
        Get-SmbServerConfiguration | Select-Object EnableSMB1Protocol,EnableSMB2Protocol,RequireSecuritySignature,EncryptData
    }
    Read-HBSection -Name 'SMBClient' -Commands 'Get-SmbClientConfiguration' -Query {
        Get-SmbClientConfiguration | Select-Object RequireSecuritySignature
    }
    foreach ($name in 'WinDefend','WdNisSvc','BFE','MpsSvc','AppIDSvc','EventLog','Wecsvc','WinRM') {
        Read-HBSection -Name ('Service:'+$name) -Commands 'Get-Service' -Query {
            Get-Service -Name $name | Select-Object Name,Status,StartType
        }
    }
    Read-HBEvents -Channel 'Microsoft-Windows-Windows Defender/Operational' -Ids 1116,1117,1121,1122,1123,1124,5007,5013
    Read-HBEvents -Channel 'Microsoft-Windows-CodeIntegrity/Operational' -Ids 3033,3063,3065,3066,3076,3077,3089,3099
    Read-HBEvents -Channel 'Microsoft-Windows-AppLocker/EXE and DLL' -Ids 8002,8003,8004
    Read-HBEvents -Channel 'Microsoft-Windows-AppLocker/MSI and Script' -Ids 8005,8006,8007,8028,8029
    Read-HBEvents -Channel 'Microsoft-Windows-LAPS/Operational' -Ids 10003,10004,10005,10018,10020
    Read-HBEvents -Channel 'System' -Provider 'Microsoft-Windows-Wininit' -Ids 12,13,14,15,16,17
    Read-HBEvents -Channel 'Security' -Ids 5152,5157
)
[pscustomobject]@{
    SchemaVersion=1
    ComputerName=$env:COMPUTERNAME
    CollectedUtc=(Get-Date).ToUniversalTime().ToString('o')
    EventWindowStartUtc=$start.ToUniversalTime().ToString('o')
    Sections=$sections
}
