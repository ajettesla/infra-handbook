BeforeAll {
    . "$PSScriptRoot/ConvertFrom-AuditXml.ps1"
    $script:sample = [xml]@'
<Event xmlns="http://schemas.microsoft.com/win/2004/08/events/event">
<System><Provider Name="Lab"/><EventID>4624</EventID><Version>2</Version>
<TimeCreated SystemTime="2026-01-02T00:00:00Z"/><Computer>lab.test</Computer></System>
<EventData><Data Name="TargetUserName">lab</Data>
<Data Name="SubjectUserName">actor</Data><Data Name="TargetLogonId">0x77</Data></EventData>
</Event>
'@
}
Describe 'ConvertFrom-AuditXml' {
    It 'distinguishes actor and target by name' {
        $row = ConvertFrom-AuditXml $script:sample
        $row.Target | Should -Be 'lab'
        $row.Actor | Should -Be 'actor'
        $row.Session | Should -Be '0x77'
        $row.NewProcess | Should -BeNullOrEmpty
    }
    It 'recognizes alternate payloads without inventing fields' {
        $doc = [xml]'<Event><System><Provider Name="Lab"/><EventID>1203</EventID><TimeCreated SystemTime="2026-01-01T00:00:00Z"/></System><UserData><Example/></UserData></Event>'
        $row = ConvertFrom-AuditXml $doc
        $row.HasUserData | Should -BeTrue
        $row.Actor | Should -BeNullOrEmpty
    }
}
