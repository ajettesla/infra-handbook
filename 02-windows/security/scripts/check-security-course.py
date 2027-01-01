#!/usr/bin/env python3
"""Static consistency checks for the Chapter 19 study material (not Windows tests)."""
import csv
import re
import uuid
from pathlib import Path

chapter = Path(__file__).resolve().parents[1]
windows = chapter.parent
docs = chapter / 'docs'
index = (windows / '19-security' / 'README.md').read_text()
menu = (windows / 'mkdocs.yml').read_text()
main = (docs / 'security-complete.md').read_text()
links = re.findall(r'\[19\.(\d{2}) [^\]]+\]\(\.\./security/docs/([^\)]+)\)', index)
assert [n for n, _ in links] == [f'{i:02d}' for i in range(1, 13)], links
assert len(list(docs.glob('*.md'))) == 13
for i, (number, name) in enumerate(links):
    body = (docs / name).read_text()
    assert f'Further study 19.{number}' in body
    assert f'security/docs/{name}' in menu
    assert f']({name})' in main
    assert '(security-complete.md)' in body
    assert 'Live validation pending' in body or 'Live test pending' in body
    assert '~~~' not in body
    if i+1 < len(links):
        assert f']({links[i+1][1]})' in body, name
    if i:
        assert f']({links[i-1][1]})' in body, name
with (chapter / 'config/asr-rule-reference.csv').open(newline='') as f:
    rows = list(csv.DictReader(f))
guids = [str(uuid.UUID(row['RuleGuid'])) for row in rows]
assert len(guids) == len(set(guids)) == 19
assert all(row['Dependencies'] and row['Review'] for row in rows)
table = (docs / 'attack-surface-protection.md').read_text()
assert set(guids) == set(re.findall(r'^\| ([0-9a-f-]{36}) \|', table, re.M))
script = (chapter / 'scripts/Get-ProtectionSnapshot.ps1').read_text()
for forbidden in ('Get-LapsADPassword', '-AsPlainText', 'KeyProtector', 'Set-MpPreference', 'New-NetFirewallRule', 'Set-NetFirewallProfile', 'Export-Csv', 'Out-File', 'Invoke-Command', 'Invoke-WebRequest'):
    assert forbidden.lower() not in script.lower(), forbidden
for marker in ('NoEvents', 'Unavailable', 'QueryFailed', 'MaxEventsPerChannel', 'Truncated'):
    assert marker in script, marker
print('PASS: 13 linked lessons, 19 unique ASR GUIDs, ordered navigation and read-only snapshot static checks.')
