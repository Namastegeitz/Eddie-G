#!/usr/bin/env python3
"""Pack this skill for claude.ai (Settings > Capabilities > Skills).

Usage: python3 pack_zip.py <out.zip>

Copies the crew's agent briefs (.claude/agents/live-*.md, the source of truth) into the zip's
agents/ folder, so the skill works where .claude/agents does not exist.
"""
import pathlib
import sys
import zipfile

skill = pathlib.Path(__file__).resolve().parents[1]
agents = skill.parents[1] / 'agents'


def main(out):
    with zipfile.ZipFile(out, 'w', zipfile.ZIP_DEFLATED) as z:
        for f in sorted(skill.rglob('*')):
            if f.is_file() and '__pycache__' not in f.parts:
                z.write(f, f'{skill.name}/{f.relative_to(skill)}')
        for f in sorted(agents.glob('live-*.md')):
            z.write(f, f'{skill.name}/agents/{f.name}')
    print(out)
    for n in zipfile.ZipFile(out).namelist():
        print('  ' + n)


if __name__ == '__main__':
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
