"""Check the single book, its reading order, service exercises and table links."""
import csv
import json
from pathlib import Path
import re
from xml.etree import ElementTree

import yaml

ROOT = Path(__file__).resolve().parents[1]
DOCS = ROOT / 'docs'
BOOK = DOCS / 'logging.md'


def require(passed, message):
    if not passed:
        raise ValueError(message)


def check():
    nav = yaml.safe_load((ROOT.parent / 'mkdocs.yml').read_text(encoding='utf-8'))['nav']
    extra = {'event-log-architecture.md', 'event-query-tools.md',
             'audit-policy-implementation.md', 'object-access-auditing.md',
             'event-field-correlation.md', 'audit-generation-labs.md',
             'channel-retention-lab.md', 'logging-investigation.md'}
    require({p.name for p in DOCS.glob('*.md')} ==
            {BOOK.name, 'log-lifecycle.md', 'audit-policy-reference.md'} | extra,
            'Unexpected logging reference set')
    logging_nav = next(item['17 Windows logging and auditing'] for item in nav if '17 Windows logging and auditing' in item)
    require({'Windows logging book': 'logging/docs/logging.md'} in logging_nav, 'Book missing from menu')
    require({'Log lifecycle, rotation and automation': 'logging/docs/log-lifecycle.md'} in logging_nav, 'Lifecycle missing from menu')
    require({'Advanced audit policy categories and event IDs': 'logging/docs/audit-policy-reference.md'} in logging_nav,
            'Audit policy reference missing from menu')
    catalogue = (DOCS / 'audit-policy-reference.md').read_text(encoding='utf-8')
    with (ROOT / 'config/audit-policy-event-map.csv').open(encoding='utf-8', newline='') as stream:
        audit_rows = list(csv.DictReader(stream))
    counts = {'System': 5, 'Logon/Logoff': 12, 'Object Access': 14, 'Privilege Use': 3,
              'Detailed Tracking': 6, 'Policy Change': 6, 'Account Management': 6,
              'DS Access': 4, 'Account Logon': 4}
    require({r['Category'] for r in audit_rows} == set(counts), 'Audit categories mismatch')
    for category, count in counts.items():
        require(len({r['Subcategory'] for r in audit_rows if r['Category'] == category}) == count,
                f'Audit subcategory count mismatch: {category}')
    audit_keys = [(r['Category'], r['Subcategory'], r['Provider'], r['EventID']) for r in audit_rows]
    require(len(set(audit_keys)) == len(audit_keys), 'Duplicate audit mapping')
    blanks = {r['Subcategory']: r['Status'] for r in audit_rows if not r['EventID']}
    require(blanks == {'Access Rights': 'unverified', 'Other Account Logon Events': 'reserved'},
            'Unmapped policies must remain explicit')
    # Compare each catalogue table with its machine-readable counterpart, including provider.
    heading = None
    mapped = set()
    for line in catalogue.splitlines():
        match = re.match(r'^### \d+\.\d+ (.+)$', line)
        if match:
            heading = match.group(1)
        match = re.match(r'^\| (\d{4})( \(AD FS Auditing\))? \| ([^|]+?) \| ([^|]+?) \| (.+) \|$', line)
        if match:
            event_id, adfs, keyword, status, meaning = match.groups()
            mapped.add((heading, 'AD FS Auditing' if adfs else 'Microsoft-Windows-Security-Auditing',
                        event_id, keyword, status.lower().replace(' ', '-'), meaning))
    require(mapped == {(r['Subcategory'], r['Provider'], r['EventID'], r['AuditKeyword'],
                        r['Status'], r['Meaning']) for r in audit_rows if r['EventID']},
            'Audit Markdown/CSV event mapping mismatch')
    matrix = (DOCS / 'audit-generation-labs.md').read_text(encoding='utf-8')
    exercise_rows = dict(re.findall(r'^\| ([^|]+?) \| ([0-9, ]+|—) \| [^|]+ \| [^|]+ \|$', matrix, re.M))
    require(set(exercise_rows) == {r['Subcategory'] for r in audit_rows},
            'Every audit subcategory must have an exercise or observation')
    for subcategory, event_ids in exercise_rows.items():
        allowed = {r['EventID'] for r in audit_rows if r['Subcategory'] == subcategory}
        selected = {i.strip() for i in event_ids.split(',')} if event_ids != '—' else {''}
        require(selected <= allowed, f'Exercise uses unmapped ID: {subcategory}')
    for path in DOCS.glob('*.md'):
        if path == BOOK:
            continue
        lesson = path.read_text(encoding='utf-8')
        require(lesson.count(chr(96)*3) % 2 == 0, f'Unclosed example: {path.name}')
        for block in re.findall(r'^```xml\n(.*?)^```', lesson, re.S | re.M):
            ElementTree.fromstring(block)
    snapshot = (ROOT / 'scripts/Get-LoggingEvidenceSnapshot.ps1').read_text(encoding='utf-8')
    require(all(x in snapshot for x in ('MaxRows', 'NoEvents', 'QueryFailed', 'Truncated',
            'ChannelDisabled', 'NotPresent', 'Get-WinEvent', 'IncludeAuditPolicy')),
            'Snapshot needs bounded samples and explicit statuses')
    require(not re.search(r'^\s*(?:Set|Add|Remove|Install|Restart|Stop|Clear|Enable|Disable|Export)-'
                          r'(?:WinEvent|EventLog|Item|Service|ItemProperty)|^\s*auditpol\.exe\s+/(?:set|clear|restore|remove)',
                          snapshot, re.M | re.I), 'Snapshot must remain read-only')
    print('PASS eleven logging lessons, 60 exercises and read-only snapshot guards')
    require(len(re.findall(r'^### (?:[2-9]|10)\.\d+ ', catalogue, re.M)) == sum(counts.values()),
            'Missing audit subcategory heading')
    print(f'PASS {sum(counts.values())} audit subcategories, {len(audit_rows)} catalogue rows')
    text = BOOK.read_text(encoding='utf-8')
    require(text.count('```') % 2 == 0, 'Unclosed example')
    for block in re.findall(r'^```xml\n(.*?)^```', text, re.S | re.M):
        ElementTree.fromstring(block)
    prose = re.sub(r'^```[^\n]*\n.*?^```$', '', text, flags=re.M | re.S)
    require(len(re.findall(r'^# ', prose, re.M)) == 1, 'One book title expected')
    parts = re.split(r'^## Part (\d+) .+\n', prose, flags=re.M)
    require(parts[1::2] == list('12345678'), 'Expected eight ordered parts')
    expected = [4, 3, 9, 3, 6, 38, 5, 3]
    for i, body in enumerate(parts[2::2], 1):
        sections = re.split(r'^### (\d+\.\d+) .+\n', body, flags=re.M)
        numbers = [f'{i}.{j}' for j in range(1, expected[i-1] + 1)]
        require(sections[1::2] == numbers, f'Check order in Part {i}')
        require(f'#### Check your understanding of Part {i}' in body, f'No review in Part {i}')
        if i == 6:
            headings = {'Prerequisites', 'Steps', 'What you should see', 'If it goes wrong',
                        'Restore and verify', 'References',
                        'Before you start:', 'What it proves and doesn\'t prove:',
                        'Undo:', 'Reference:',
                        'Find the matching guide',
                        'Check your understanding of Part 6',
                        'How printing works: the full process flow', 'Words used in the service index'}
            for number, section in zip(numbers, sections[2::2]):
                found = re.findall(r'^#### (.+)$', section, re.M)
                # Strip HTML tags from found headings
                found_clean = [re.sub(r'<[^>]+>', '', h).strip() for h in found]
                require(all(h in headings for h in found_clean), f'Check service {number}: found {found_clean}')
    # Check Part 1 explains before running commands (Quick Start before Part 1 is exempt)
    part1_marker = '## Part 1 Understand'
    part2_marker = '## Part 2 Read'
    if part1_marker in text and part2_marker in text:
        part1_content = text.split(part1_marker)[1].split(part2_marker)[0]
        require('```powershell' not in part1_content, 'Explain before running commands in Part 1')
    else:
        require('```powershell' not in text.split('## Part 2 Read')[0], 'Explain before running commands')
    for definition, use in [('A **log**', '### 1.1 '), ('A **provider**', '### 1.2 '),
                            ('A **channel**', '### 1.2 '), ('A **query**', '### 2.2 '),
                            ('A **DACL**', '### 3.5 '), ('A **GPO**', '### 3.3 '),
                            ('A **parser**', '### 5.2 ')]:
        require(prose.index(definition) < prose.index(use), f'Define {definition} earlier')
    redirects = json.loads((ROOT.parents[1] / 'tools/logging-redirects.json').read_text(encoding='utf-8'))
    require(len(redirects) == sum(expected) + 1, 'Check former lesson and glossary routes')
    with (ROOT / 'config/windows-logging-matrix.csv').open(encoding='utf-8', newline='') as stream:
        links = {row['Technology']: row['Guide in docs'] for row in csv.DictReader(stream)}
    for guide in links.values():
        require(guide.startswith('README.md#') and guide.partition('#')[2] in redirects.values(),
                f'Missing book section for {guide}')
    for key, section in {'DHCP leases': '618', 'Task execution': '620', 'Process': '36',
                         'IIS': '622', 'Firewall traffic': '613', 'Forwarding': '52',
                         'AD FS credentials': '66', 'AD attribute': '63'}.items():
        require(links[key].startswith(f'README.md#{section}-'), f'Check lookup for {key}')
    print(f'PASS one book, eight parts, {sum(expected)} sections, {len(links)} settings and XML')


if __name__ == '__main__':
    check()
