"""Static guards for the chapter's example structure; not Windows runtime validation."""
from pathlib import Path
import re
import xml.etree.ElementTree as ET
import yaml

ROOT = Path(__file__).resolve().parents[1]
DOCS = ROOT/'docs'
CONFIG = ROOT/'config'
LESSONS = {
    'collection-complete.md', 'collection-architecture.md', 'wef-transport-security.md',
    'wef-subscriptions.md', 'wef-subscription-operations.md', 'sysmon-implementation.md',
    'agent-pipeline.md', 'file-log-collection.md', 'collection-reliability.md',
    'collection-validation.md'
}

def require(ok, msg):
    if not ok:
        raise ValueError(msg)

require({p.name for p in DOCS.glob('*.md')} == LESSONS, 'Collection lessons missing')
nav = yaml.safe_load((ROOT.parent/'mkdocs.yml').read_text())['nav']
entries = next(x['18 Log collection'] for x in nav if '18 Log collection' in x)
require({Path(next(iter(e.values()))).name for e in entries} == LESSONS, 'Missing nav')
index = (ROOT.parent/'18-collection/README.md').read_text()
require(all('collection/docs/'+name in index for name in LESSONS), 'Missing index link')
book = (DOCS/'collection-complete.md').read_text()
require(list(map(int,re.findall(r'^\| (\d+) \|',book,re.M))) == list(range(1,30))+[255],
        'Original Sysmon reference incomplete')
for p in DOCS.glob('*.md'):
    text = p.read_text()
    prose = re.sub(r'(?ms)^```[^\n]*\n.*?^```$', '', text)
    require(len(re.findall(r'(?m)^# ',prose)) == 1,'One title: '+p.name)
    require(text.count(chr(96)*3)%2 == 0,'Unclosed example: '+p.name)
    for xml in re.findall(r'^\x60\x60\x60xml\n(.*?)^\x60\x60\x60',text,re.M|re.S):
        ET.fromstring(xml)
    for block in re.findall(r'^\x60\x60\x60yaml\n(.*?)^\x60\x60\x60',text,re.M|re.S):
        yaml.safe_load(block)
for p in CONFIG.glob('*.xml'):
    ET.parse(p)
q = ET.parse(CONFIG/'wef-application-query.xml').getroot()
ns = {'s':'http://schemas.microsoft.com/2006/03/windows/events/subscription'}
sub = ET.parse(CONFIG/'wef-source-lab.template.xml').getroot()
embed = ET.fromstring(sub.findtext('s:Query',namespaces=ns).strip())
query = q.find('./Query/Select').text
require(query == embed.find('./Query/Select').text and 'EventID=901' in query and 'HB-WEF-Lab' in query,
        'WEF query mismatch')
require('REPLACE_WITH_LAB_GROUP_SID' in sub.findtext('s:AllowedSourceDomainComputers',namespaces=ns),
        'Source template must require scoped authorization')
require(sub.findtext('s:ReadExistingEvents',namespaces=ns) == 'false','No automatic replay in lab')
agent = yaml.safe_load((CONFIG/'otel-windows-agent.lab.yaml').read_text())
gateway = yaml.safe_load((CONFIG/'otel-loopback-gateway.lab.yaml').read_text())
fileagent = yaml.safe_load((CONFIG/'otel-file-input.lab.yaml').read_text())
for cfg in (agent,gateway,fileagent):
    for name in cfg['service'].get('extensions',[]):
        require(name in cfg['extensions'], 'Extension undefined')
    for pipe in cfg['service']['pipelines'].values():
        for section in ('receivers','processors','exporters'):
            require(all(name in cfg.get(section,{}) for name in pipe.get(section,[])), 'Unwired component')
require(agent['exporters']['otlp/local']['endpoint'] ==
        gateway['receivers']['otlp']['protocols']['grpc']['endpoint'] == '127.0.0.1:4317',
        'Only loopback for insecure demo')
aquery = ET.fromstring(agent['receivers']['windowseventlog/application']['query'])
require(aquery.find('./Query/Select').text == query,'Marker query differs between WEF and agent')
require(agent['receivers']['windowseventlog/application']['storage'] !=
        agent['exporters']['otlp/local']['sending_queue']['storage'], 'Separate bookmark and queue state')
require(fileagent['receivers']['filelog/lab']['storage'] in fileagent['service']['extensions'],
        'File input offsets must persist')
sysmon = ET.parse(CONFIG/'sysmon-scoped-lab.xml').getroot()
require(not any(x.tag.startswith('FileBlock') for x in sysmon.iter()),'Lab must not install prevention rule')
script = (ROOT/'scripts/Get-CollectionMarkerEvidence.ps1').read_text()
require(all(x in script for x in ('ValidatePattern','MaxCandidates','Truncated','NoCandidates','NoMarker',
        'QueryFailed','Get-WinEvent','OriginalComputer','XmlRecordId','ReaderRecordId','QueryUTC')),
        'Read-only bounded query statuses')
require(not re.search(r'(?im)^\s*(?:Set|New|Clear|Remove|Stop|Start|Restart|Enable|Disable|Export)-'
                      r'(?:Item|WinEvent|EventLog|Service)|^\s*(?:wecutil|auditpol|eventcreate)\.exe',script),
        'Evidence script must not mutate state')
print('PASS ten collection lessons, Sysmon catalogue, WEF XML/query scope, OTel pipeline wiring, XML/YAML and read-only evidence guards')
