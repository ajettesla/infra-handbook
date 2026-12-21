"""Check the learning order and service-guide contract independently of a Windows host."""
import csv
from pathlib import Path
import re
from xml.etree import ElementTree

import yaml

ROOT = Path(__file__).resolve().parents[1]
DOCS = ROOT / 'docs'


def require(passed, message):
    if not passed:
        raise ValueError(message)


def pages(nodes):
    for mapping in nodes:
        for label, item in mapping.items():
            if isinstance(item, list):
                yield from pages(item)
            else:
                yield label, Path(item).name


def check():
    nav = yaml.safe_load((ROOT.parent / 'mkdocs.yml').read_text(encoding='utf-8'))['nav']
    course, = (item['Windows logging'] for item in nav if 'Windows logging' in item)
    start, glossary, *parts = course
    require(start == {'Start here': 'logging/docs/README.md'}, 'Start page missing')
    require(glossary == {'Glossary': 'logging/docs/glossary.md'}, 'Glossary missing')
    require(len(parts) == 8, 'Expect eight parts')
    ordered = []
    for i, group in enumerate(parts, 1):
        (part, entries), = group.items()
        require(part.startswith(f'{i} · '), f'Part order changed at {part}')
        lessons = list(pages(entries))
        require(lessons, f'Empty part {part}')
        for j, (label, name) in enumerate(lessons, 1):
            require(label.startswith(f'{i}.{j} · '), f'Lesson number mismatch for {name}')
            ordered.append(name)
            text = (DOCS / name).read_text(encoding='utf-8')
            require(re.search(r'^\*\*(Tutorial|How-to|Concept|Reference)\*\* · ', text, re.M),
                    f'No lesson type in {name}')
            require('(glossary.md)' in text and '(README.md#test-status)' in text, name)
            require(text.count('```') % 2 == 0, f'Unclosed example in {name}')
            for block in re.findall(r'^```xml\n(.*?)^```', text, re.S | re.M):
                ElementTree.fromstring(block)
            if i == 6:
                headings = ['Prerequisites', 'Steps', 'What you should see', 'If it goes wrong',
                            'Restore and verify', 'References']
                positions = [text.index('\n## ' + heading + '\n') for heading in headings]
                require(positions == sorted(positions), f'Service guide structure changed in {name}')
    for name, following in zip(ordered, ordered[1:] + ['README.md']):
        last = (DOCS / name).read_text(encoding='utf-8').strip().splitlines()[-1]
        require(last.startswith('**Next**') and last.endswith('(' + following + ')'),
                f'Next lesson should point from {name} to {following}')
    with (ROOT / 'config/windows-logging-matrix.csv').open(encoding='utf-8', newline='') as stream:
        links = {row['Technology']: row['Guide in docs'] for row in csv.DictReader(stream)}
    for key, page in {'DHCP leases': 'dhcp.md', 'Task execution': 'tasks.md',
                      'Process': 'process-creation.md', 'IIS': 'iis.md',
                      'Firewall traffic': 'firewall.md', 'Forwarding': 'wef.md',
                      'AD FS credentials': '05-adfs-auditing.md',
                      'AD attribute': '03-directory-objects.md'}.items():
        require(links.get(key) == page, f'Check the lesson for {key}')
    print(f'PASS eight parts, {len(ordered)} lessons, ordered links, service sections, XML and source routing')


if __name__ == '__main__':
    check()
