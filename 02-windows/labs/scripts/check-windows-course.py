"""Guard the course index and event reference lists without accessing a live lab."""
import csv
from pathlib import Path
import re
import xml.etree.ElementTree as ET

import yaml

ROOT = Path(__file__).resolve().parents[2]
REQUESTED = {
    1102, 4616, 4624, 4625, 4634, 4647, 4648, 4656, 4657, 4660, 4662, 4663,
    4670, 4672, 4688, 4689, 4697, 4698, 4699, 4700, 4701, 4702, 4704, 4705,
    4706, 4707, 4713, 4716, 4719, 4720, 4722, 4723, 4724, 4725, 4726, 4727,
    4728, 4729, 4732, 4733, 4738, 4739, 4740, 4741, 4742, 4743, 4756, 4757,
    4767, 4768, 4769, 4770, 4771, 4772, 4773, 4776, 4778, 4779, 4781, 4800,
    4801, 5136, 5137, 5138, 5139, 5140, 5141, 5142, 5143, 5144, 5145, 7036,
    7040, 7045,
}
DEFINED_ONLY = {4772, 4773}


def read(name):
    return (ROOT / name).read_text(encoding="utf-8")


def require(condition, detail):
    if not condition:
        raise ValueError(detail)


def check_reading_order():
    """Keep the physical folders, website menu, main links and worksheet distinct."""
    nav = yaml.safe_load(read("mkdocs.yml"))["nav"]
    numbers = [f"{i:02d}" for i in range(24)] + ["99"]
    expected = []
    main = []
    listed = set()
    for prefix, section in zip(numbers, nav, strict=True):
        (label, lessons), = section.items()
        require(label.startswith(prefix + " "), f"Wrong chapter number in menu: {label}")
        paths = [next(iter(lesson.values())) for lesson in lessons]
        folder = paths[0].split("/")[0]
        require(folder and not folder[0].isdigit(), f"Canonical source folder unexpectedly changed: {folder}")
        require(all(p.startswith(folder + "/docs/") for p in paths), label)
        require(not listed.intersection(paths), f"Duplicate lesson: {label}")
        listed.update(paths)
        expected.append(prefix + "-" + folder)
        main.append(paths[0])
    actual = sorted(p.name for p in ROOT.iterdir() if p.is_dir() and re.fullmatch(r"\d{2}-[a-z][a-z-]+", p.name))
    require(actual == expected, "Numbered reading folder order differs from navigation")
    require(all((ROOT / chapter / "README.md").is_file() for chapter in actual), "Missing folder index")
    require(all(f"]({chapter}/README.md)" in read("README.md") for chapter in actual), "Missing directory entry")
    for chapter, path in zip(actual, main):
        require(f"](../{path})" in read(f"{chapter}/README.md"), f"Missing main lesson link: {chapter}")
    require(listed == {p.relative_to(ROOT).as_posix() for p in ROOT.glob("*/docs/*.md")},
            "A Windows lesson is missing or duplicated in the course menu")
    import posixpath
    for i, path in enumerate(main[:-1]):
        # Only the on-premises main path is chained; folder 99 stays optional.
        source = read(path)
        require(f"**Chapter {numbers[i]} —" in source, f"Missing chapter indicator: {path}")
        for neighbor in (i - 1, i + 1):
            if 0 <= neighbor < len(main) - 1:
                relative = posixpath.relpath(main[neighbor], posixpath.dirname(path))
                require(f"]({relative})" in source.split("\n> **Status", 1)[0][:6500],
                        f"Missing reading-order link from {path} to {main[neighbor]}")
        require("#reading-order)" in source[:6500], f"Missing course map link: {path}")
    require("outside the on-premises course" in read(main[-1])[:6500], "Optional material")
    repo = ROOT.parent
    # Verify repository-relative links that point into Windows, including indexes in other categories.
    count = 0
    for page in repo.rglob("*.md"):
        if ".git" in page.parts or "site" in page.parts:
            continue
        for match in re.finditer(r"\]\(([^()#\s:]+\.md)(?=[#)])", page.read_text(encoding="utf-8")):
            destination = (page.parent / match[1]).resolve()
            if destination.is_relative_to(ROOT.resolve()):
                require(destination.is_file(), f"{page.relative_to(repo)}: {match[1]}")
                count += 1
    print(f"PASS {len(actual)} numbered reading folders, {len(listed)} navigable lessons, {count} Windows file links")


def check_course():
    course = read("overview/docs/overview-complete.md").split("\n# Windows Course Map", 1)[1]
    rows = re.findall(r"^\| (\d+) \| ([^|]+) \| ([^|]+) \| ([^|]+) \|$", course, re.M)
    require([int(row[0]) for row in rows] == list(range(1, 68)), "Expected modules 1 to 67")
    require(re.findall(r"^## Part (\d+) ", course, re.M) == list(map(str, range(1, 19))), "Parts")
    with (ROOT / "labs/config/windows-lab-results.csv").open(encoding="utf-8", newline="") as f:
        header, *worksheet = csv.reader(f)
    require(len(rows) == len(worksheet), "Wrong number of worksheet rows")
    for (num, topic, links, result), record in zip(rows, worksheet):
        require("](" in links and ".md" in links, f"Missing lesson for {topic}")
        require(len(record) == len(header) and record[:4] == [num, topic, result, "Untested"]
                and not any(record[4:]), f"Inconsistent or populated worksheet for {num}")


def check_books():
    for path, counts in [
        ("powershell/docs/powershell-complete.md", [12, 11, 7, 9, 9, 1, 2, 2, 2, 6, 1, 7, 6, 4, 5, 4]),
    ]:
        source = read(path)
        parts = re.split(r"^## Part (\d+) .+$", source, flags=re.M)
        require(parts[1::2] == [str(i) for i in range(1, len(counts)+1)], path)
        for i, (part, size) in enumerate(zip(parts[2::2], counts), 1):
            sections = re.findall(r"^### (\d+\.\d+) ", part, re.M)
            require(sections == [f"{i}.{j}" for j in range(1, size+1)], f"{path} part {i}")
        require(source.count("```") % 2 == 0 and "```powershell" in source, path)
    for path, chapters, counts in [
        ("accounts/docs/accounts-complete.md", list(range(1, 13)), {1:5, 2:6, 3:5, 4:3, 5:4, 6:7, 7:6, 8:4, 9:5, 10:4, 11:5, 12:4}),
        ("services/docs/services-complete.md", list(range(1, 13)), {1:5, 2:5, 3:4, 4:4, 5:5, 6:3, 7:5, 8:4, 9:5, 10:4, 11:3, 12:3}),
        ("scheduled-tasks/docs/scheduled-tasks-complete.md", list(range(1, 13)), {1:5, 2:5, 3:4, 4:4, 5:4, 6:5, 7:4, 8:5, 9:5, 10:4, 11:3, 12:4}),
        ("scheduled-tasks/docs/task-scheduler-reference.md", list(range(1, 9)), {1:4, 2:2, 3:1, 4:4, 5:2, 6:2, 7:3, 8:3}),
        ("registry/docs/registry-complete.md", list(range(1, 13)), {1:5, 2:5, 3:4, 4:6, 5:5, 6:4, 7:4, 8:5, 9:4, 10:3, 11:4, 12:4}),
        ("registry/docs/registry-implementation.md", list(range(1, 6)), {1:4, 2:4, 3:5, 4:3, 5:2}),
    ]:
        source = read(path)
        prose = re.sub(r"^```[^\n]*\n.*?^```$", "", source, flags=re.M | re.S)
        require([int(i) for i in re.findall(r"^## (\d+)\. ", prose, re.M) if int(i) != 0] == chapters, path)
        for part, count in counts.items():
            sections = re.findall(rf"^### {part}\.(\d+) ", prose, re.M)
            require(sections == list(map(str, range(1, count+1))), f"{path} part {part}")
        require(source.count("```") % 2 == 0, path)
    for path in [
        "scheduled-tasks/docs/task-scheduler-reference.md", "logging/docs/log-lifecycle.md",
        "tools/docs/system-and-performance.md", "tools/docs/network-diagnostics.md",
        "tools/docs/sysinternals.md", "server-roles/docs/roles-operations.md",
        "active-directory/docs/group-policy.md", "overview/docs/windows-coverage-review.md",
        "recovery/docs/backup-bare-metal-forest.md",
        "active-directory/docs/group-policy-advanced.md",
        "active-directory/docs/ad-lds.md",
        "active-directory/docs/ad-rms.md",
        "active-directory/docs/directory-engine-ldap.md",
        "active-directory/docs/identity-lifecycle.md",
        "active-directory/docs/replication-topology.md",
        "active-directory/docs/directory-audit-operations.md",
        "active-directory/docs/ad-lab-checklist.md",
        "storage/docs/iscsi-dedup.md",
        "storage/docs/vss-dfsr.md",
        "storage/docs/disks-volumes-and-spaces.md",
        "storage/docs/ntfs-and-file-tools.md",
        "storage/docs/smb-file-services.md",
        "powershell/docs/dsc.md",
        "powershell/docs/jea.md",
        "powershell/docs/runspaces.md",
        "server-roles/docs/hyper-v.md",
        "server-roles/docs/failover-clustering.md",
        "server-roles/docs/iis-implementation.md",
        "internals/docs/kernel-drivers-memory.md",
        "basics/docs/windows-deployment.md",
        "basics/docs/windows-packaging-servicing.md",
    ]:
        source = read(path)
        require(source.startswith("# ") and source.count("```") % 2 == 0, path)
    require({p.name for p in (ROOT / "powershell/docs").glob("*.md")} ==
            {"powershell-complete.md", "dsc.md", "jea.md", "runspaces.md"},
            "PowerShell must have one core book and three advanced projects")
    require({p.name for p in (ROOT / "storage/docs").glob("*.md")} ==
            {"storage-complete.md", "iscsi-dedup.md", "vss-dfsr.md", "disks-volumes-and-spaces.md",
             "ntfs-and-file-tools.md", "smb-file-services.md"},
            "Expected main storage book and five companion lessons")
    require({p.name for p in (ROOT / "active-directory/docs").glob("*.md")} ==
            {"active-directory-complete.md", "directory-engine-ldap.md", "identity-lifecycle.md",
             "replication-topology.md", "directory-audit-operations.md", "group-policy.md",
             "group-policy-advanced.md", "ad-lds.md", "ad-rms.md", "ad-lab-checklist.md"},
            "Expected ten AD and Group Policy lessons")
    require({p.name for p in (ROOT / "authentication/docs").glob("*.md")} ==
            {"authentication-complete.md", "local-logon-sessions.md", "kerberos-ticket-lifecycle.md",
             "ntlm-negotiate.md", "service-authentication-delegation.md", "credential-protection.md",
             "authentication-evidence.md"}, "Expected seven authentication lessons")
    require({p.name for p in (ROOT / "certificates/docs").glob("*.md")} ==
            {"certificates-complete.md", "crypto-trust-stores.md", "ca-architecture-deployment.md",
             "templates-enrollment.md", "publication-revocation.md", "certificate-service-bindings.md",
             "certificate-command-reference.md", "certificate-audit-security.md", "pki-operations-recovery.md"},
            "Expected nine AD CS lessons")
    pki_audit = read("certificates/docs/certificate-audit-security.md")
    require([int(i) for i in re.findall(r"^\| (\d{4}) \|", pki_audit, re.M)] == list(range(4868, 4901)),
            "Expected complete ordered CA event reference")
    require("EDITF_AUDITCERTTEMPLATELOAD" in pki_audit and "CA\\AuditFilter 127" in pki_audit,
            "CA audit needs OS, filter and template-load controls")
    pki_snapshot = read("certificates/scripts/Get-PkiHealthSnapshot.ps1")
    require(all(item in pki_snapshot for item in ("MaxRows", "QueryFailed", "PossiblyTruncated",
            "Get-WinEvent", "NoEvents", "NoItems", "4868..4900")), "PKI snapshot needs bounded evidence")
    require(not re.search(r"^\s*(?:Set|Remove|New|Add|Import|Export|Restore|Restart|Stop|Clear)-"
                          r"(?:Certificate|PfxCertificate|ItemProperty|CARoleService|CATemplate|Service|EventLog)\b",
                          pki_snapshot, re.M), "PKI snapshot must not change system state or export keys")
    require({p.name for p in (ROOT / "ad-fs/docs").glob("*.md")} ==
            {"ad-fs-complete.md", "federation-fundamentals.md", "farm-architecture-deployment.md",
             "saml-wsfed-trusts.md", "oauth-oidc-appgroups.md", "claims-authentication-policy.md",
             "wap-scale-network.md", "federation-audit-security.md", "federation-operations-recovery.md"},
            "Expected nine AD FS lessons")
    adfs_audit = read("ad-fs/docs/federation-audit-security.md")
    require([int(i) for i in re.findall(r"^\| (\d{4}) \|", adfs_audit, re.M)] == list(range(1200, 1208)),
            "AD FS basic audit event reference incomplete")
    adfs_snapshot = read("ad-fs/scripts/Get-AdfsHealthSnapshot.ps1")
    require(all(x in adfs_snapshot for x in ("MaxRows", "Get-WinEvent", "NoEvents", "QueryFailed",
                                             "ValidateSet('Federation','Proxy')")), "AD FS snapshot needs bounded results")
    require(not re.search(r"^\s*(?:Set|Add|Remove|Install|Export|Restart|Stop|Clear)-(?:Adfs|WebApplicationProxy|PfxCertificate|Service|EventLog)",
                          adfs_snapshot, re.M), "AD FS snapshot must remain read-only")
    require({p.name for p in (ROOT / "remote-management/docs").glob("*.md")} ==
            {"remote-management.md", "rpc-dcom-smb.md", "wmi-cim-wql.md", "winrm-wsman.md",
             "powershell-remoting.md", "rdp-rds.md", "windows-openssh.md",
             "delegated-automation.md", "remote-management-audit.md"},
            "Expected nine remote management lessons")
    tools = {p.name for p in (ROOT / "tools/docs").glob("*.md")}
    require(tools == {"system-and-performance.md", "network-diagnostics.md", "sysinternals.md",
                      "netsh.md", "process-and-handles.md", "resource-memory.md",
                      "performance-counters.md", "procmon-file-registry.md", "socket-packet-tools.md",
                      "etw-wpr-wpa.md", "autoruns-integrity.md", "system-device-diagnostics.md",
                      "crash-dump-debugging.md", "diagnostic-operations.md"},
            "Expected fourteen diagnostic tool lessons")
    diag = read("tools/scripts/Get-DiagnosticSnapshot.ps1")
    require(all(x in diag for x in ("MaxRows", "NoRows", "NoEvents", "QueryFailed",
                                     "PossiblyTruncated", "ChannelDisabled", "Get-NetUDPEndpoint",
                                     "Get-Counter", "MaxEvents")),
            "Diagnostic snapshot must distinguish bounded query results")
    require(not re.search(r"^\s*(?:Set|Add|Remove|Install|Restart|Stop|Clear|Enable|Disable|Export)-"
                          r"(?:Net|Service|Process|EventLog|Volume|Item|WindowsFeature|Counter|WinEvent)",
                          diag, re.M), "Diagnostic snapshot must remain read-only")
    roles = {p.name for p in (ROOT / "server-roles/docs").glob("*.md")}
    require(roles == {"server-roles-complete.md", "roles-operations.md", "iis-implementation.md",
                      "hyper-v.md", "failover-clustering.md", "nps-radius.md", "rras-vpn.md",
                      "print-services.md", "wsus-update-management.md", "wds-pxe-deployment.md",
                      "rds-deployment.md", "network-load-balancing.md", "role-audit-operations.md"},
            "Expected thirteen server role lessons")
    role_audit = read("server-roles/docs/role-audit-operations.md")
    require(all(x in role_audit for x in ("6272", "6273", "6274", "6275", "307", "1069",
                                          "1135", "1205", "1177", "Network Policy Server", "retention")),
            "Server role audit map incomplete")
    role_snapshot = read("server-roles/scripts/Get-ServerRoleSnapshot.ps1")
    require(all(x in role_snapshot for x in ("MaxRows", "NoEvents", "QueryFailed", "PossiblyTruncated",
                                             "ChannelDisabled", "NotPresent", "Get-NetUDPEndpoint")),
            "Role snapshot needs bounded queries and explicit status")
    require(not re.search(r"^\s*(?:Set|Add|Remove|Install|Restart|Stop|Clear|Enable|Disable|Export)-"
                          r"(?:WindowsFeature|VM|Cluster|Service|Printer|WinEvent|EventLog|Nps|Web)", role_snapshot, re.M),
            "Role snapshot must remain read-only")
    remote_audit = read("remote-management/docs/remote-management-audit.md")
    require(all(x in remote_audit for x in ("4624", "4825", "5145", "5157", "5858", "1149",
                                            "4104", "OpenSSH/Operational")), "Remote audit map incomplete")
    remote_snapshot = read("remote-management/scripts/Get-RemoteManagementSnapshot.ps1")
    require(all(x in remote_snapshot for x in ("MaxRows", "NoEvents", "QueryFailed",
                                              "PossiblyTruncated", "ChannelDisabled", "IncludeWfp")),
            "Remote management snapshot must distinguish bounded query states")
    require(not re.search(r"^\s*(?:Set|Add|Remove|Install|Export|Restart|Stop|Clear|Enable|Disable)-"
                          r"(?:NetFirewall|ItemProperty|Service|EventLog|PSRemoting|PSSession|WindowsCapability)",
                          remote_snapshot, re.M), "Remote management snapshot must remain read-only")
    auth_evidence = read("authentication/scripts/Get-AuthenticationEvidence.ps1")
    require(all(item in auth_evidence for item in ("Get-WinEvent", "MaxPerId", "NoEvents",
            "QueryFailed", "PossiblyTruncated", "ValidateSet('Local','Resource','Authority')")),
            "Authentication evidence needs bounded queries and explicit result states")
    require(not re.search(r"^\s*(?:Set|Remove|Clear|New|Add|Enable|Disable|Reset|Unlock)-"
                          r"(?:AD\w+|Local\w+|WinEvent|EventLog|ComputerSecureChannel)\b",
                          auth_evidence, re.M), "Authentication evidence must not mutate system state")
    ad_health = read("active-directory/scripts/Get-DirectoryHealthSnapshot.ps1")
    require(all(item in ad_health for item in ("Get-ADRootDSE", "Get-ADReplicationPartnerMetadata",
            "Get-ADReplicationFailure", "Status='Error'")), "AD snapshot needs explicit query status")
    require(not re.search(r"^\s*(?:Set|Remove|New|Add|Clear|Enable|Disable|Move|Restore|Sync)-AD\w+\b",
                          ad_health, re.M), "AD snapshot must not mutate directory state")
    health = read("storage/scripts/Get-StorageHealthSnapshot.ps1")
    require(all(item in health for item in ("QueryFailed", "MaxEvents", "Get-WinEvent", "Get-Partition", "Get-Volume")),
            "Storage snapshot needs bounded queries and explicit failure state")
    require(not re.search(r"^\s*(?:Set|Remove|New|Initialize|Clear|Format|Resize|Repair|Stop)-"
                          r"(?:Disk|Partition|Volume|PhysicalDisk|StoragePool|VirtualDisk|StorageJob)\b",
                          health, re.M), "Storage health snapshot must not mutate storage")
    for path in (ROOT / "scheduled-tasks/docs").glob("*.md"):
        for index, block in enumerate(re.findall(r"^```xml[ \t]*\n(.*?)^```[ \t]*$", path.read_text(encoding="utf-8"), re.M | re.S), 1):
            # Well-formedness only; target Task Scheduler schema and registration require Windows.
            body = block.strip()
            try:
                ET.fromstring(body if body.startswith("<?xml") else f"<Fragments>{body}</Fragments>")
            except ET.ParseError as error:
                raise AssertionError(f"{path} XML block {index}: {error}") from error
    print("PASS Windows core books, supplemental reference and scheduled-task XML well-formedness")


def check_diagram_coverage():
    """Require at least one well-formed Mermaid fence in each on-premises chapter.

    This is a coverage and fence check, not a full Mermaid grammar or render test.
    The optional hybrid/cloud chapter is outside the Windows on-premises course.
    """
    count = 0
    chapters = 0
    for path in sorted(ROOT.glob("*/docs/*.md")):
        if path.relative_to(ROOT).as_posix() == "hybrid-identity/docs/hybrid-identity-complete.md":
            continue
        text = path.read_text(encoding="utf-8")
        blocks = re.findall(r"^```mermaid[ \t]*\n(.*?)^```[ \t]*$", text, re.M | re.S)
        starts = len(re.findall(r"^```mermaid[ \t]*$", text, re.M))
        require(blocks and len(blocks) == starts, f"Missing or unclosed Mermaid diagram: {path}")
        for block in blocks:
            require(re.match(r"(?:flowchart|graph|sequenceDiagram|stateDiagram(?:-v2)?|classDiagram|erDiagram|journey|gantt|mindmap|pie|timeline)\b", block.lstrip()),
                    f"Expected a Mermaid diagram declaration: {path}")
        count += len(blocks)
        chapters += 1
    print(f"PASS Mermaid coverage: {count} diagrams in {chapters} on-premises chapters")


def check_logging():
    with (ROOT / "logging/config/windows-logging-matrix.csv").open(encoding="utf-8", newline="") as f:
        rows = list(csv.DictReader(f))
    by_channel = {"System": set(), "Security": set()}
    for row in rows:
        channel = row["Log channel or source"]
        if channel in by_channel:
            ids = row["Event IDs or record types"]
            for start, end in re.findall(r"\b(\d{4})(?:[–-](\d{4}))?\b", ids):
                by_channel[channel].update(range(int(start), int(end or start) + 1))
    for event in REQUESTED - DEFINED_ONLY:
        channel = "System" if event in (7036, 7040, 7045) else "Security"
        require(event in by_channel[channel], f"Missing {channel} event {event}")
    for event in DEFINED_ONLY:
        require(event not in by_channel["Security"], f"Unexpected generated event {event}")
        require(any(f"No generated {event}" in row["Additional requirement"] for row in rows),
                f"Missing exception for {event}")
    book = read("logging/docs/logging.md")
    guide = book.split("\n### 7.1 ", 1)[1].split("\n### 7.2 ", 1)[0]
    listed = [int(x) for x in re.findall(r"^\| (\d{4}) \|", guide, re.M)]
    require(REQUESTED <= set(listed) and len(listed) == len(set(listed)), "Event guide missing or duplicate IDs")
    sysmon = read("collection/docs/collection-complete.md")
    ids = [int(x) for x in re.findall(r"^\| (\d+) \|", sysmon, re.M)]
    require(ids == list(range(1, 30)) + [255], "Sysmon reference incomplete")


def check_detections():
    catalogue = read("detections/docs/detections-complete.md")
    actual = re.findall(r"^\| (\d+\.\d+) ", catalogue, re.M)
    expected = [f"{area}.{i}" for area, count in enumerate([18, 24, 23, 16, 13], 53)
                for i in range(1, count + 1)]
    require(actual == expected, "Detection catalogue numbering or coverage changed")
    examples = read("detections/docs/detections-complete.md")
    block, = re.findall(r"^```yaml\n(.*?)^```", examples, re.S | re.M)
    sample = yaml.safe_load(block)
    require(sample["detection"]["selection"]["EventID"] == 4728, "Wrong Sigma example")


if __name__ == "__main__":
    check_reading_order()
    check_course()
    check_books()
    check_diagram_coverage()
    check_logging()
    check_detections()
    print("PASS 67 modules, requested IDs, 30 Sysmon entries, 94 cases and sample Sigma YAML")

