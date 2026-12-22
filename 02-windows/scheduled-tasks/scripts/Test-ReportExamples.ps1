# Run under Windows PowerShell 5.1 on a disposable runner. Never register a task.
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$report = Join-Path $PSScriptRoot '..\..\powershell\scripts\ChannelHealth.ps1'
$check = Join-Path $PSScriptRoot 'Test-ChannelReport.ps1'
$dir = Join-Path $env:TEMP ([guid]::NewGuid().ToString())
$file = $null
$null = New-Item -Path $dir -ItemType Directory
try {
    $begin = [DateTimeOffset]::UtcNow
    $exe = Join-Path $PSHOME 'powershell.exe'
    & $exe -NoProfile -NonInteractive -File $report -OutputDirectory $dir
    if ($LASTEXITCODE -ne 0) { throw 'Report generation failed' }
    $end = [DateTimeOffset]::UtcNow
    $files = @(Get-ChildItem -LiteralPath $dir -Filter '*.csv' -File)
    if ($files.Count -ne 1) { throw 'Expected a single fresh report' }
    $file = $files[0].FullName
    $params = @{
        LiteralPath = $file
        Since = $begin
        Until = $end
        ExpectedIdentity = [Security.Principal.WindowsIdentity]::GetCurrent().Name
    }
    $good = & $check @params
    if ($good.Result -ne 'Matched' -or $good.ChannelCount -ne 2) { throw 'Valid report rejected' }
    Write-Output 'PASS local Windows report with both channels'
    $original = [IO.File]::ReadAllBytes($file)
    foreach ($case in 'stale','future','account','machine','duplicate','missing','mixed','details') {
        [IO.File]::WriteAllBytes($file,$original)
        $test = $params.Clone()
        $sample = @(Import-Csv -LiteralPath $file -Encoding UTF8)
        switch ($case) {
            'stale'     { $test.Since = $end.AddDays(1); $test.Until = $end.AddDays(2); $reason = 'timestamp outside' }
            'future'    { $test.Since = $begin.AddDays(-2); $test.Until = $begin.AddDays(-1); $reason = 'timestamp outside' }
            'account'   { $sample[1].Identity = 'test\other'; $reason = 'Unexpected account' }
            'machine'   { $sample[1].Computer = 'not-this-lab-host'; $reason = 'Unexpected computer' }
            'duplicate' { $sample[1].Channel = $sample[0].Channel; $reason = 'one Application' }
            'missing'   { $sample = @($sample[0]); $reason = 'exactly two' }
            'mixed'     { $sample[1].Utc = '20000101T000000000Z'; $reason = 'different runs' }
            'details'   { $sample[0].CapacityBytes = 'unknown'; $reason = 'Invalid channel' }
        }
        $sample | Export-Csv -LiteralPath $file -Encoding UTF8 -NoTypeInformation
        try {
            $null = & $check @test
            throw "Accepted invalid case $case"
        } catch {
            if ($_.Exception.Message -notmatch $reason) { throw }
        }
        Write-Output "PASS rejected $case"
    }
    [IO.File]::WriteAllBytes($file,$original)
    if ((& $check @params).Result -ne 'Matched') { throw 'Repeat check failed' }
    $action = New-ScheduledTaskAction -Execute $exe -WorkingDirectory $dir
    $trigger = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(5)
    $settings = New-ScheduledTaskSettingsSet -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Minutes 5)
    $definition = New-ScheduledTask -Action $action -Trigger $trigger -Settings $settings
    if ($definition.Actions[0].Execute -ne $exe) { throw 'Unexpected action path' }
    Write-Output 'PASS task definition in memory only'
} finally {
    if ($file -and (Test-Path -LiteralPath $file)) { Remove-Item -LiteralPath $file }
    [IO.Directory]::Delete($dir,$false)
}
