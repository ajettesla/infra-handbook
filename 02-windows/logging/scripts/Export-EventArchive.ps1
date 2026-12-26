#requires -Version 5.1
<#
.SYNOPSIS
Creates uniquely named EVTX snapshots plus a hash manifest. Never clears a log.
.DESCRIPTION
ArchiveRoot must already exist, be private, and have approved adequate space.
Snapshots may overlap and cannot guarantee continuous event coverage.
Run as an account authorized for selected channels. No automatic deletion.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$ArchiveRoot,
    [ValidateNotNullOrEmpty()][string[]]$LogName = @('Application','System')
)
$ErrorActionPreference = 'Stop'
$root = Get-Item -LiteralPath $ArchiveRoot -ErrorAction Stop
if (-not $root.PSIsContainer -or $root.PSProvider.Name -ne 'FileSystem') {
    throw 'ArchiveRoot must be an existing approved filesystem directory.'
}
$run = [datetime]::UtcNow.ToString('yyyyMMddTHHmmssZ') + '-' + [guid]::NewGuid().ToString('N')
$rows = foreach ($name in $LogName) {
    $utc = [datetime]::UtcNow.ToString('o')
    $file = $null; $hash = $null; $size = $null; $status = 'Failed'
    try {
        $log = Get-WinEvent -ListLog $name -ErrorAction Stop
        if ($log.RecordCount -eq 0) { $status = 'Empty' }
        elseif ($null -eq $log.RecordCount) { throw 'Record count unavailable' }
        else {
            $safe = $name -replace '[^a-zA-Z0-9._-]','_'
            $file = Join-Path $root.FullName ($safe + '-' + $run + '-' + [guid]::NewGuid().ToString('N') + '.evtx')
            & "$env:SystemRoot\System32\wevtutil.exe" epl $name $file /ow:false | Out-Null
            $code = $LASTEXITCODE
            if ($code -ne 0) { throw "wevtutil export failed with $code" }
            $null = Get-WinEvent -Path $file -MaxEvents 1 -ErrorAction Stop
            $hash = (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash
            $size = (Get-Item -LiteralPath $file).Length
            $status = 'VerifiedReadable'
        }
    } catch {
        Write-Warning "Export did not verify for channel $name"
    }
    [pscustomobject]@{
        Computer = $env:COMPUTERNAME
        ExportUtc = $utc
        LogName = $name
        FileName = if ($file) { Split-Path -Leaf $file } else { $null }
        SizeBytes = $size
        SHA256 = $hash
        Status = $status
    }
}
$manifest = Join-Path $root.FullName ("manifest-$run.csv")
$rows | Export-Csv -LiteralPath $manifest -NoTypeInformation -Encoding UTF8 -NoClobber
$rows
if ($rows | Where-Object Status -eq 'Failed') { exit 1 }
exit 0
