"""Render the narrow MkDocs view from the full CSV. No Windows access needed."""
import argparse
import csv
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GROUPS = {
    '01': 'Log health',
    '20': 'Desktop, devices, network and clock',
    '02': 'AD accounts, groups and policy',
    '03': 'AD object access and changes',
    '09': 'Directory scope and replication',
    '10': 'NTDS and LDAP',
    '05': 'AD FS and Web Application Proxy',
    '06': 'Kerberos, NTLM and logons',
    '11': 'Authentication and policy diagnostics',
    '12': 'Certificate services',
    '07': 'Processes, tasks, PowerShell and Sysmon',
    '13': 'WMI, RDP, network access and firewall',
    '16': 'Registry, files, shares and devices',
    '17': 'DNS and DHCP',
    '18': 'Other Windows services and applications',
    '08': 'Forwarding',
}
GUIDE_GROUPS = {
    "36-record-process-creation-and-arguments": "07",
    "37-powershell-logging-across-two-shells": "07",
    "38-choose-a-sysmon-test-configuration": "07",
    "42-protect-evidence-and-investigate-gaps": "01",
    "52-forward-windows-events-to-a-collector": "08",
    "610-wmi-and-winrm-logging": "13",
    "611-remote-desktop-and-gateway-sessions": "13",
    "612-nps-radius-and-vpn-accounting": "13",
    "613-firewall-decisions-and-changes": "13",
    "614-registry-value-auditing": "16",
    "615-ntfs-files-and-network-shares": "16",
    "616-device-attachment-and-removable-files": "16",
    "617-dns-changes-queries-and-debug-files": "17",
    "618-dhcp-lease-and-configuration-logging": "17",
    "619-service-installation-and-state": "07",
    "62-ad-accounts-computers-and-groups": "02",
    "620-scheduled-task-changes-and-execution": "07",
    "621-lock-unlock-and-clock-changes": "20",
    "622-iis-access-logs-and-request-tracing": "18",
    "623-defender-antivirus-activity": "18",
    "624-applocker-and-app-control-decisions": "18",
    "625-bitlocker-protection-history": "18",
    "626-windows-laps-backup-and-read-audits": "18",
    "627-print-jobs-and-queues": "18",
    "628-background-transfer-jobs": "18",
    "629-windows-update-activity": "18",
    "63-ad-object-changes-and-access": "03",
    "630-hyper-v-host-and-guest-events": "18",
    "631-cluster-membership-and-health": "18",
    "632-entra-connect-sync-operations": "18",
    "633-exchange-server-audit-and-transport-logs": "18",
    "634-sql-server-audit-and-diagnostic-files": "18",
    "64-ad-scope-and-replication": "09",
    "65-ldap-and-directory-diagnostics": "10",
    "66-ad-fs-sign-in-and-token-auditing": "05",
    "67-ntlm-kerberos-and-logon-results": "06",
    "68-kerberos-netlogon-and-tls-traces": "11",
    "69-ad-cs-issuance-and-template-auditing": "12",
    "73-source-inventory-and-field-reference": "20"
}


def render():
    rows = {k: [] for k in GROUPS}
    seen = set()
    with (ROOT / 'config/windows-logging-matrix.csv').open(encoding='utf-8-sig', newline='') as stream:
        reader = csv.reader(stream)
        columns = next(reader)
        if len(columns) != 25:
            raise ValueError('Expected 25 columns')
        for row in reader:
            if len(row) != len(columns) or not all(cell.strip() for cell in row):
                raise ValueError(f'Incomplete row {reader.line_num}')
            tech, control, channel, ids, extra, host, tier, volume = row[:8]
            ref, page = row[-2:]
            if tech in seen or tier not in ('Essential','Extended','Diagnostic'):
                raise ValueError(tech)
            seen.add(tech)
            if not ref.startswith('https://learn.microsoft.com/') or not page.startswith('README.md#') or page.split('#')[-1] not in GUIDE_GROUPS:
                raise ValueError(ref + ' ' + page)
            if not channel.startswith(('app:', 'trace:', 'file:')) and channel.startswith('Microsoft-Windows-'):
                channel = channel[len('Microsoft-Windows-'):]
            section = page.split('#')[-1]
            fields = [f'[{tech}](#{section}) · {host}', f'{control}. {extra}', f'{channel} · {ids}', f'{tier} · {volume}']
            rows[GUIDE_GROUPS[section]].append('| ' + ' | '.join(s.replace('|', r'\|') for s in fields) + ' |')
    output = f'**{len(seen)} entries** grouped by source. The short view omits the Microsoft-Windows- prefix. Use full names from the CSV or installed host.\n'
    for key, title in GROUPS.items():
        if not rows[key]:
            raise ValueError('Missing group ' + title)
        output += '\n#### ' + title + '\n\n| Source and host | Control and extra condition | Channel and records | Class and volume |\n|---|---|---|---|\n'
        output += '\n'.join(rows[key]) + '\n'
    return output.rstrip()


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    page = ROOT / 'docs/logging.md'
    text = page.read_text(encoding='utf-8')
    start, end = '<!-- windows-settings:start -->', '<!-- windows-settings:end -->'
    if text.count(start) != 1 or text.count(end) != 1 or text.index(start) >= text.index(end):
        raise SystemExit('Missing or duplicate settings table boundaries')
    head, tail = text.split(start)[0], text.split(end)[1]
    result = head + start + '\n\n' + render() + '\n\n' + end + tail
    if args.check:
        if text != result:
            raise SystemExit('Rebuild with python 02-windows/logging/scripts/render-logging-table.py')
        print('PASS book settings table and CSV')
    else:
        page.write_text(result, encoding='utf-8')
