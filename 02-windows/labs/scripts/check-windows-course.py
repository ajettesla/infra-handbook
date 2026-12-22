"""Guard the course index and event reference lists without accessing a live lab."""
import csv
from pathlib import Path
import re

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


def check_course():
    course = read("overview/docs/01-course-map.md")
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
        ("services/docs/01-service-identity.md", [2, 3, 2, 2, 3]),
        ("scheduled-tasks/docs/01-task-history.md", [2, 2, 2, 2, 3, 3]),
        ("powershell/docs/README.md", [3, 4, 3, 2, 5, 5, 4, 4, 3, 3]),
    ]:
        source = read(path)
        parts = re.split(r"^## Part (\d+) .+$", source, flags=re.M)
        require(parts[1::2] == [str(i) for i in range(1, len(counts)+1)], path)
        for i, (part, size) in enumerate(zip(parts[2::2], counts), 1):
            sections = re.findall(r"^### (\d+\.\d+) ", part, re.M)
            require(sections == [f"{i}.{j}" for j in range(1, size+1)], f"{path} part {i}")
        require(source.count("```") % 2 == 0 and "```powershell" in source, path)
    print("PASS Windows services, Task Scheduler and PowerShell chapter order")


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
    book = read("logging/docs/README.md")
    guide = book.split("\n### 7.1 ", 1)[1].split("\n### 7.2 ", 1)[0]
    listed = [int(x) for x in re.findall(r"^\| (\d{4}) \|", guide, re.M)]
    require(set(listed) == REQUESTED and len(listed) == len(REQUESTED), "Event guide missing or duplicate IDs")
    sysmon = read("collection/docs/17-sysmon-and-defender.md")
    ids = [int(x) for x in re.findall(r"^\| (\d+) \|", sysmon, re.M)]
    require(ids == list(range(1, 30)) + [255], "Sysmon reference incomplete")


def check_detections():
    catalogue = read("detections/docs/01-catalogue.md")
    actual = re.findall(r"^\| (\d+\.\d+) ", catalogue, re.M)
    expected = [f"{area}.{i}" for area, count in enumerate([18, 24, 23, 16, 13], 53)
                for i in range(1, count + 1)]
    require(actual == expected, "Detection catalogue numbering or coverage changed")
    examples = read("detections/docs/02-event-sequences.md")
    block, = re.findall(r"^```yaml\n(.*?)^```", examples, re.S | re.M)
    sample = yaml.safe_load(block)
    require(sample["detection"]["selection"]["EventID"] == 4728, "Wrong Sigma example")


if __name__ == "__main__":
    check_course()
    check_books()
    check_logging()
    check_detections()
    print("PASS 67 modules, 74 requested IDs, 30 Sysmon entries, 94 cases and sample Sigma YAML")

