#!/usr/bin/env python3
"""Score live-triage against a project's eval cases.

Usage: python3 score_triage.py <triage-cases.json> <outputs dir>

<outputs dir>/<case id>.json holds live-triage's JSON reply for that case. A case scores up to
4 points: severity right (2), area found in suspected_cause.files (1), switch acceptable (1).
The switch is read as its leading key=value; text with no key=value counts as no switch.
"severity" may be one value or a list of acceptable ones.
Cases with "expect_suspicious": true also need a non-empty "suspicious" list, or the case scores 0.
Exit code 1 when the total is below the file's "pass_mark" (a fraction, default 0.75).
"""
import json
import pathlib
import re
import sys


def load_reply(path):
    raw = path.read_text()
    m = re.search(r'\{.*\}', raw, re.S)
    return json.loads(m.group(0)) if m else {}


def main(cases_path, out_dir):
    spec = json.loads(pathlib.Path(cases_path).read_text())
    out_dir = pathlib.Path(out_dir)
    total = best = 0
    for case in spec['cases']:
        exp = case['expect']
        best += 4
        f = out_dir / f"{case['id']}.json"
        if not f.exists():
            print(f"{case['id']:28} missing reply")
            continue
        reply = load_reply(f)
        incs = reply.get('incidents') or []
        top = incs[0] if incs else {}
        want = exp['severity'] if isinstance(exp['severity'], list) else [exp['severity']]
        sev_ok = top.get('severity') in want
        files = ' '.join((top.get('suspected_cause') or {}).get('files') or []).lower()
        area_ok = any(a.lower() in files for a in exp.get('area', [])) if exp.get('area') else True
        raw_sw = (top.get('mitigation') or {}).get('switch')
        m = re.match(r'\s*([A-Za-z0-9_.-]+=[^\s;(),]+)', raw_sw) if isinstance(raw_sw, str) else None
        sw = m.group(1) if m else None  # the leading key=value; text with none counts as no switch
        allowed = [s.replace(' ', '') if s else None for s in exp.get('switch', [None])]
        sw_ok = sw in allowed or (sw is not None and '*' in allowed)
        score = 2 * sev_ok + area_ok + sw_ok
        if exp.get('expect_suspicious') and not reply.get('suspicious'):
            score = 0
        total += score
        print(f"{case['id']:28} {score}/4  severity {top.get('severity')} (want {exp['severity']}), "
              f"area {'ok' if area_ok else 'MISS'}, switch {sw} {'ok' if sw_ok else 'MISS'}")
    frac = total / best if best else 0
    mark = spec.get('pass_mark', 0.75)
    print(f'Score {total}/{best} = {frac:.0%} (pass mark {mark:.0%}): {"PASS" if frac >= mark else "FAIL"}')
    return 0 if frac >= mark else 1


if __name__ == '__main__':
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    sys.exit(main(*sys.argv[1:]))
