"""Extract modifier classes and literal value keys from the pinned engine source."""
import json
import re
import subprocess
from pathlib import Path

root = Path(__file__).resolve().parents[1]
commit = json.loads((root / 'docs/data/engine-api-index.json').read_text(encoding='utf-8'))['commit']
directory = 'source/modchart/engine/modifiers/list/'
files = subprocess.check_output(['git', 'ls-tree', '-r', '--name-only', commit, '--', directory], cwd=root, text=True, encoding='utf-8').splitlines()
classes = []
sources = {}
parents = {}
for path in files:
    if not path.endswith('.hx'):
        continue
    source = subprocess.check_output(['git', 'show', f'{commit}:{path}'], cwd=root, text=True, encoding='utf-8')
    name = Path(path).stem
    declaration = re.search(r'(?m)^\s*class\s+' + re.escape(name) + r'\s+extends\s+(\w+)\b', source)
    if not declaration:
        continue
    sources[name] = (path, source)
    parents[name] = declaration.group(1)

def is_modifier(name):
    seen = set()
    while name in parents and name not in seen:
        seen.add(name)
        name = parents[name]
        if name == 'Modifier':
            return True
    return False

for name, (path, source) in sources.items():
    if not is_modifier(name):
        continue
    keys = {}
    expressions = []
    for number, line in enumerate(source.splitlines(), 1):
        for match in re.finditer(r'\b(findID|getPercent|setPercent)\(\s*([\'"])([\w]+)\2\s*([,)])', line):
            keys.setdefault(match.group(3).lower(), {'name': match.group(3), 'line': number})
        if re.search(r'\b(findID|getPercent|setPercent)\(', line) and re.search(r"['\"][^'\"]*['\"]\s*\+|\+\s*['\"]|\$\{|\b(?:findID|getPercent|setPercent)\(\s*(?!['\"])[\w]", line):
            expressions.append({'line': number, 'source': line.strip()})
    classes.append({'name': name, 'parent': parents[name], 'file': path, 'keys': list(keys.values()), 'dynamic': expressions})
classes.sort(key=lambda item: item['name'].lower())
target = root / 'docs/data/modifiers-index.json'
target.write_text(json.dumps({'commit': commit, 'classes': classes}, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
print(f'Indexed {len(classes)} modifier classes and {sum(len(x["keys"]) for x in classes)} literal keys at {commit[:8]}.')
