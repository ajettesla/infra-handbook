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
    "protect-logs.md": "01",
    "process-creation.md": "07",
    "services.md": "07",
    "tasks.md": "07",
    "sysmon.md": "07",
    "rdp.md": "13",
    "nps.md": "13",
    "firewall.md": "13",
    "files-shares.md": "16",
    "removable.md": "16",
    "dhcp.md": "17",
    "iis.md": "18",
    "defender.md": "18",
    "app-control.md": "18",
    "bitlocker.md": "18",
    "laps.md": "18",
    "print.md": "18",
    "bits.md": "18",
    "updates.md": "18",
    "hyper-v.md": "18",
    "clustering.md": "18",
    "entra-connect.md": "18",
    "exchange.md": "18",
    "sql-server.md": "18",
    "wef.md": "08",
    "desktop.md": "20"
}

HEADER = """# Windows logging settings by event ID

**Reference** · Intermediate · Server 2022 and Windows 11  \n[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)\n\n[Interpret individual Security and System IDs](21-event-catalogue.md) · **[Open the full 25-column CSV](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/config/windows-logging-matrix.csv)** · [Download CSV](https://raw.githubusercontent.com/ajettesla/infra-handbook/main/02-windows/logging/config/windows-logging-matrix.csv) · [Logging lab and scripts](README.md)

Search for an event number or the activity, then follow the linked source for the commands, prerequisites [conditions that must be met], test and cleanup. The host column identifies the machine making the decision. **S** means Success, **F** Failure and **SF** both in the audit policy. A setting can cover events with different outcomes. An enabled policy only affects future activity.

| Class | Suggested use |
|---|---|
| Essential | Start with this evidence on applicable roles. Verify capacity and sensitive field handling first |
| Extended | Select for a defined system, investigation need or detection |
| Diagnostic | Enable briefly for one issue, cap disk usage, restore the original settings |

These are lab priorities. Volume is an estimate of relative load for a busy role. The reference scope is Server 2022 and Windows 11, with exceptions noted. The CSV distinguishes a known starting state from a setting that must be measured. Domain policy, product version and prior changes can override a default. Read [effective policy](01-log-types.md) before applying any configuration. Do not execute the CSV as a script.

**4772 and 4773** are defined but not generated. Use [the Kerberos failure paths](06-authentication.md) instead. For lock, unlock and system time see [the source inventory](20-source-inventory.md).\n\n## Read a row from left to right

1. For **5136**, go to the writing DC, check Directory Service Changes and verify a matching SACL [object audit rules]. Change a disposable user's description. A read alone is the negative test.
2. For **1203**, check the AD FS node's service right and Application Generated policy, then both farm audit selections and level. Verify an actual failed fresh credential check. An existing sign-in session may skip that step.
3. Use the [delivery lab](08-delivery.md) for example XML, private capture commands, collection settings, field checks and a sample rule. The CSV gives a capture method for each record format. Some sources have no XML event or universal event ID. File codes, HTTP status and native product records have different meanings.

## Working with the full sheet

Import the CSV as UTF-8 with the event column treated as text. Filter Host, Tier and Expected volume. A wildcard in the channel column is for discovery. Resolve it to an installed internal name before creating an input. Commands may be inspection commands. Review linked guides before changing policy. A plus sign in a verification cell separates independent checks. The command, service and object settings can all be required.

Bindplane and Splunk columns describe the input for **direct** reads. For forwarded copies select ForwardedEvents on the collector instead. UDM [Unified Data Model] cells identify checks and a few documented mappings. Verify against the chosen feed and actual parsed data. A suggested field, sample or test is not proof of live coverage. Keep raw logs and local test results out of this public sheet.

"""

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
            if not ref.startswith('https://learn.microsoft.com/') or not (ROOT/'docs'/page).is_file():
                raise ValueError(ref + ' ' + page)
            if not channel.startswith(('app:', 'trace:', 'file:')) and channel.startswith('Microsoft-Windows-'):
                channel = channel[len('Microsoft-Windows-'):]
            fields = [f'[{tech}]({page}) · {host}', f'{control}. {extra}', f'{channel} · {ids}', f'{tier} · {volume}']
            rows[GUIDE_GROUPS.get(page, page[:2])].append('| ' + ' | '.join(s.replace('|', r'\|') for s in fields) + ' |')
    output = HEADER + f'**{len(seen)} entries** grouped by source. The short view omits the Microsoft-Windows- prefix. Use full names from the CSV or installed host.\n'
    for key, title in GROUPS.items():
        if not rows[key]:
            raise ValueError('Missing group ' + title)
        output += '\n## ' + title + '\n\n| Source and host | Control and extra condition | Channel and records | Class and volume |\n|---|---|---|---|\n'
        output += '\n'.join(rows[key]) + '\n'
    return output + """
## Maintain the table

Edit the CSV in `02-windows/logging/config` first. From the repository root run `python 02-windows/logging/scripts/render-logging-table.py` and commit both the CSV and this generated page. The build checks them with `--check`.

---

**Next** · [7.3 · Source inventory and field reference](20-source-inventory.md)
"""

if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    page = ROOT / 'docs/19-logging-matrix.md'
    result = render()
    if args.check:
        if page.read_text(encoding='utf-8') != result:
            raise SystemExit('Rebuild with python 02-windows/logging/scripts/render-logging-table.py')
        print('PASS logging table, guide paths and CSV')
    else:
        page.write_text(result, encoding='utf-8')

