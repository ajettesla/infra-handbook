function ConvertFrom-AuditXml {
    [CmdletBinding()]
    param([Parameter(Mandatory, ValueFromPipeline)][xml]$Document)
    process {
        $e = $Document.DocumentElement
        $sys = $e.System
        $map = @{}
        foreach ($node in $e.SelectNodes("*[local-name()='EventData']/*[local-name()='Data']")) {
            $key = $node.GetAttribute('Name')
            if ($key) { $map[$key] = $node.InnerText }
        }
        [pscustomobject]@{
            HostName = [string]$sys.Computer
            Provider = $sys.Provider.GetAttribute('Name')
            Id = [int]$sys.EventID
            Version = [string]$sys.Version
            RecordId = [string]$sys.EventRecordID
            TimeUtc = $sys.TimeCreated.GetAttribute('SystemTime')
            Actor = $map['SubjectUserName']
            Target = $map['TargetUserName']
            Session = $map['TargetLogonId']
            ActorSession = $map['SubjectLogonId']
            NewProcess = $map['NewProcessName']
            Attribute = $map['AttributeLDAPDisplayName']
            ActivityId = if ($sys.Correlation) { $sys.Correlation.GetAttribute('ActivityID') }
            HasUserData = $null -ne $e.SelectSingleNode("*[local-name()='UserData']")
        }
    }
}
