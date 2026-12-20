$ErrorActionPreference='Stop'
$domain = Get-ADDomain
if ($domain.DNSRoot -ne 'lab.example') { throw 'This exercise is restricted to the lab.example test domain.' }
$base = $domain.DistinguishedName
$lab = "OU=Lab,$base"
if (Get-ADOrganizationalUnit -Filter "Name -eq 'Lab'" -SearchBase $base -SearchScope OneLevel) {
    throw 'The Lab OU already exists. Review the existing directory before continuing.'
}
foreach ($id in 'priya', 'GG_ReportReaders', 'DL_FS01_Reports_Read') {
    if (Get-ADObject -Filter "sAMAccountName -eq '$id'") {
        throw "Account or group $id already exists. No changes made."
    }
}
New-ADOrganizationalUnit -Name Lab -Path $base
foreach ($name in 'People','Groups','Workstations','Servers') {
    New-ADOrganizationalUnit -Name $name -Path $lab
}
$u = @{
    Name='Priya Test'
    GivenName='Priya'
    Surname='Test'
    SamAccountName='priya'
    UserPrincipalName='priya@lab.example'
    Path="OU=People,$lab"
    AccountPassword=(Read-Host 'Initial lab password' -AsSecureString)
    ChangePasswordAtLogon=$true
    Enabled=$true
}
New-ADUser @u
New-ADGroup -Name GG_ReportReaders -GroupCategory Security -GroupScope Global -Path "OU=Groups,$lab"
New-ADGroup -Name DL_FS01_Reports_Read -GroupCategory Security -GroupScope DomainLocal -Path "OU=Groups,$lab"
Add-ADGroupMember GG_ReportReaders -Members priya
Add-ADGroupMember DL_FS01_Reports_Read -Members GG_ReportReaders
Get-ADGroupMember DL_FS01_Reports_Read
Get-ADGroupMember DL_FS01_Reports_Read -Recursive
Get-ADUser priya -Properties Enabled, MemberOf, LockedOut, PasswordLastSet
