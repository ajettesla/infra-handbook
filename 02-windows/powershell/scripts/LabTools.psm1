# Practice commands for sections 3.2, 5.2 and 5.4.
function Measure-LabSpace {
    param([hashtable]$Free, [int]$Limit = 10)
    foreach ($name in @($Free.Keys | Sort-Object)) {
        $value = $Free[$name]
        if ($null -eq $value) { $state = 'Unknown' }
        elseif ($value -lt $Limit) { $state = 'Low' }
        else { $state = 'OK' }
        [pscustomobject]@{Volume=$name; FreeGiB=$value; State=$state}
    }
}

function Get-LabChannel {
    <#
    .SYNOPSIS
    Read one channel and retain failed reads as explicit rows.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, ValueFromPipeline)]
        [ValidateNotNullOrEmpty()]
        [string]$Name
    )
    process {
        try {
            if ($Name -match '[*?\[\]]') { throw 'Supply one exact channel name' }
            $channel = Get-WinEvent -ListLog $Name -ErrorAction Stop
            [pscustomobject]@{
                Channel=$Name
                State=if ($channel.IsEnabled) { 'Enabled' } else { 'Disabled' }
                Records=$channel.RecordCount
                Problem=$null
            }
        } catch {
            [pscustomobject]@{
                Channel=$Name
                State='Unreadable'
                Records=$null
                Problem=$_.FullyQualifiedErrorId
            }
        }
    }
}

function New-LabFolder {
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)][string]$Path)
    if (Test-Path -LiteralPath $Path) { throw 'Choose an unused path' }
    if ($PSCmdlet.ShouldProcess($Path,'Create directory')) {
        New-Item -ItemType Directory -Path $Path -ErrorAction Stop
    }
}

Export-ModuleMember -Function Measure-LabSpace, Get-LabChannel, New-LabFolder
