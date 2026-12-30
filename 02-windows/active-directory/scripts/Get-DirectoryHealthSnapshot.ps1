#Requires -Version 5.1
<#
.SYNOPSIS
Read-only, limited AD directory health inventory. No credential export or writes.
.DESCRIPTION
Requires AD RSAT and approved permissions. Each query has an explicit status.
Reports internal topology; protect the JSON and do not infer healthy from empty/error.
#>
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Server)

function Read-Section {
    param([string]$Name,[scriptblock]$Query)
    try {
        $data = @(& $Query)
        [pscustomobject]@{Name=$Name;Status='OK';Count=$data.Count;Data=$data;Error=$null}
    } catch {
        [pscustomobject]@{Name=$Name;Status='Error';Count=0;Data=@();Error=$_.Exception.Message}
    }
}

$sections = @(
    Read-Section 'RootDSE' {
        Get-ADRootDSE -Server $Server -ErrorAction Stop |
            Select-Object dnsHostName,defaultNamingContext,configurationNamingContext,schemaNamingContext,namingContexts,isSynchronized,isGlobalCatalogReady
    }
    Read-Section 'Forest' {
        Get-ADForest -Server $Server -ErrorAction Stop |
            Select-Object Name,RootDomain,ForestMode,Domains,GlobalCatalogs,SchemaMaster,DomainNamingMaster
    }
    Read-Section 'Domain' {
        Get-ADDomain -Server $Server -ErrorAction Stop |
            Select-Object DNSRoot,DomainMode,PDCEmulator,RIDMaster,InfrastructureMaster
    }
    Read-Section 'DomainControllers' {
        Get-ADDomainController -Filter * -Server $Server -ErrorAction Stop |
            Select-Object HostName,Site,IPv4Address,IsGlobalCatalog,IsReadOnly
    }
    Read-Section 'InboundPartners' {
        Get-ADReplicationPartnerMetadata -Target $Server -PartnerType Inbound -Partition '*' -ErrorAction Stop |
            Select-Object Server,Partner,Partition,LastReplicationAttempt,LastReplicationSuccess,LastReplicationResult,ConsecutiveReplicationFailures
    }
    Read-Section 'ReplicationFailures' {
        Get-ADReplicationFailure -Target $Server -ErrorAction Stop |
            Select-Object Server,Partner,FirstFailureTime,FailureCount,LastError
    }
    Read-Section 'Sites' {
        Get-ADReplicationSite -Filter * -Server $Server -ErrorAction Stop | Select-Object Name
    }
    Read-Section 'Subnets' {
        Get-ADReplicationSubnet -Filter * -Server $Server -ErrorAction Stop | Select-Object Name,Site
    }
    Read-Section 'SiteLinks' {
        Get-ADReplicationSiteLink -Filter * -Server $Server -ErrorAction Stop |
            Select-Object Name,Cost,ReplicationFrequencyInMinutes,SitesIncluded
    }
)
[pscustomobject]@{ QueriedServer=$Server; CapturedUtc=[datetime]::UtcNow.ToString('o'); Sections=$sections }
