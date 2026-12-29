"""Extract hxscript's declared global type imports from the pinned engine source."""
import json
import re
import subprocess
from pathlib import Path

root = Path(__file__).resolve().parents[1]
commit = json.loads((root / 'docs/data/engine-api-index.json').read_text(encoding='utf-8'))['commit']
path = 'source/scripting/ScriptGlobals.hx'
source = subprocess.check_output(['git', 'show', f'{commit}:{path}'], cwd=root, text=True, encoding='utf-8')
inside = False
conditions = []
entries = []
for line_number, line in enumerate(source.splitlines(), 1):
    if 'public static final TYPE_IMPORTS' in line:
        inside = True
        continue
    if not inside:
        continue
    if line.strip() == '];':
        break
    condition = re.match(r'\s*#if\s+(.+)', line)
    if condition:
        conditions.append(condition.group(1).strip())
        continue
    if re.match(r'\s*#end\b', line):
        conditions.pop()
        continue
    if re.match(r'\s*#(?:else|elseif)\b', line):
        raise ValueError(f'Unsupported conditional in TYPE_IMPORTS at line {line_number}')
    match = re.match(r"\s*'([\w.]+)'\s*,", line)
    if match:
        entries.append({'name': match.group(1), 'line': line_number, 'conditions': conditions.copy()})
if not entries or conditions:
    raise ValueError('Could not extract a complete TYPE_IMPORTS list')
target = root / 'docs/data/hscript-imports.json'
target.write_text(json.dumps({'commit': commit, 'file': path, 'entries': entries}, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
print(f'Indexed {len(entries)} declared hxscript type imports at {commit[:8]}.')
