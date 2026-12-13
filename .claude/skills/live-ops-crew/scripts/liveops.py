#!/usr/bin/env python3
"""Live-ops crew records: incidents, hash-chained hand-off log, status light, check log.

  liveops.py new    <live-ops dir> <P0|P1|P2|P3> "<title>"   create incidents/<date>-<slug>.md, print its path
  liveops.py log    <incident.md> <agent> <json file or ->    append a hand-off (hash-chained)
  liveops.py set    <incident.md> <key> <value>               change a header field (status, severity, ...)
  liveops.py verify <incident.md>                             recheck the hash chain
  liveops.py check  <live-ops dir> "<summary>"                append a dated line to checks.md
  liveops.py status <live-ops dir>                            status light from the incident files

Status values: open, mitigated, fixing, verified, released, closed, wont_fix.
Standard library only.
"""
import datetime as dt
import hashlib
import json
import pathlib
import re
import sys

STATUSES = ['open', 'mitigated', 'fixing', 'verified', 'released', 'closed', 'wont_fix']
DONE = {'closed', 'wont_fix'}
ENTRY = re.compile(r'^### (?P<ts>\S+) · (?P<agent>\S+) · hash (?P<hash>[0-9a-f]{16})\nprev: (?P<prev>[0-9a-f]{16})\n```json\n(?P<body>.*?)\n```', re.M | re.S)
GENESIS = '0' * 16


def now():
    return dt.datetime.now(dt.timezone.utc).replace(microsecond=0).isoformat().replace('+00:00', 'Z')


def header(text):
    m = re.match(r'^---\n(.*?)\n---\n', text, re.S)
    if not m:
        return {}
    out = {}
    for line in m.group(1).splitlines():
        if ':' in line:
            k, v = line.split(':', 1)
            out[k.strip()] = v.strip()
    return out


def set_field(text, key, value):
    m = re.match(r'^---\n(.*?)\n---\n', text, re.S)
    lines = m.group(1).splitlines()
    for i, line in enumerate(lines):
        if line.split(':', 1)[0].strip() == key:
            lines[i] = f'{key}: {value}'
            break
    else:
        lines.append(f'{key}: {value}')
    return '---\n' + '\n'.join(lines) + '\n---\n' + text[m.end():]


def chain(prev, ts, agent, body):
    return hashlib.sha256(f'{prev}|{ts}|{agent}|{body}'.encode()).hexdigest()[:16]


def cmd_new(d, sev, title):
    if sev not in ('P0', 'P1', 'P2', 'P3'):
        sys.exit('severity must be P0, P1, P2 or P3')
    d = pathlib.Path(d)
    (d / 'incidents').mkdir(parents=True, exist_ok=True)
    day = dt.date.today().isoformat()
    slug = re.sub(r'[^a-z0-9]+', '-', title.lower()).strip('-')[:48] or 'incident'
    path = d / 'incidents' / f'{day}-{slug}.md'
    n = 2
    while path.exists():
        path = d / 'incidents' / f'{day}-{slug}-{n}.md'
        n += 1
    path.write_text(f"""---
id: {path.stem}
title: {title}
severity: {sev}
status: open
opened: {day}
platforms:
versions:
---
# {title}

## Summary
(The lead keeps this short: what players see, the cause once known, what shipped.)

## Owner decisions
(Eddie's answers at each gate, with the date.)

## Hand-offs
<!-- Appended by liveops.py log. Do not edit by hand: the hash chain shows any change. -->
""")
    print(path)


def cmd_log(path, agent, src):
    path = pathlib.Path(path)
    raw = sys.stdin.read() if src == '-' else pathlib.Path(src).read_text()
    m = re.search(r'\{.*\}', raw, re.S)  # agents sometimes wrap JSON in a fence or a sentence
    if not m:
        sys.exit('no JSON object found')
    body = json.dumps(json.loads(m.group(0)), indent=2, ensure_ascii=False)
    text = path.read_text()
    entries = list(ENTRY.finditer(text))
    prev = entries[-1].group('hash') if entries else GENESIS
    ts = now()
    h = chain(prev, ts, agent, body)
    path.write_text(text.rstrip('\n') + f'\n\n### {ts} · {agent} · hash {h}\nprev: {prev}\n```json\n{body}\n```\n')
    print(f'logged {agent} -> {path.name} ({h})')


def cmd_set(path, key, value):
    path = pathlib.Path(path)
    if key == 'status' and value not in STATUSES:
        sys.exit('status must be one of: ' + ', '.join(STATUSES))
    text = set_field(path.read_text(), key, value)
    if key == 'status' and value in DONE:
        text = set_field(text, 'closed', dt.date.today().isoformat())
    path.write_text(text)
    print(f'{path.name}: {key} = {value}')


def cmd_verify(path):
    text = pathlib.Path(path).read_text()
    prev, ok = GENESIS, True
    for e in ENTRY.finditer(text):
        good = e.group('prev') == prev and chain(prev, e.group('ts'), e.group('agent'), e.group('body')) == e.group('hash')
        print(f"{'ok ' if good else 'BAD'} {e.group('ts')} {e.group('agent')} {e.group('hash')}")
        ok &= good
        prev = e.group('hash')
    print('chain intact' if ok else 'CHAIN BROKEN: an entry was edited, removed or reordered')
    return 0 if ok else 1


def cmd_check(d, summary):
    p = pathlib.Path(d) / 'checks.md'
    if not p.exists():
        p.write_text('# Live checks\n\nOne line per check, newest last.\n\n')
    with p.open('a') as f:
        f.write(f'- {now()} {summary}\n')
    print(f'logged check in {p}')


def cmd_status(d):
    d = pathlib.Path(d)
    rows = []
    for f in sorted((d / 'incidents').glob('*.md')):
        h = header(f.read_text())
        if h:
            rows.append(h)
    active = [r for r in rows if r.get('status') not in DONE]
    p0 = [r for r in active if r.get('severity') == 'P0' and r.get('status') not in ('released',)]
    p1 = [r for r in active if r.get('severity') == 'P1']
    watching = [r for r in active if r.get('status') == 'released']
    last = None
    checks = d / 'checks.md'
    if checks.exists():
        found = re.findall(r'^- (\S+)', checks.read_text(), re.M)
        last = found[-1] if found else None
    light = 'RED' if p0 else 'AMBER' if (p1 or watching) else 'GREEN'
    print(f'Status: {light}')
    print(f'  open incidents: {len(active)} (P0 {len(p0)}, P1 {len(p1)}), released and watching: {len(watching)}, closed: {len(rows) - len(active)}')
    print(f'  last live check: {last or "never"}')
    for r in sorted(active, key=lambda r: r.get('severity', 'P9')):
        print(f"  - {r.get('severity')} {r.get('status'):9} {r.get('id')}: {r.get('title')}")
    return 0


def main(a):
    cmds = {'new': (cmd_new, 3), 'log': (cmd_log, 3), 'set': (cmd_set, 3), 'verify': (cmd_verify, 1),
            'check': (cmd_check, 2), 'status': (cmd_status, 1)}
    if not a or a[0] not in cmds or len(a) - 1 != cmds[a[0]][1]:
        sys.exit(__doc__)
    return cmds[a[0]][0](*a[1:]) or 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
