"""Compare documented callback names with literal dispatches in the pinned source."""
import json
import re
import subprocess
from pathlib import Path

root = Path(__file__).resolve().parents[1]
data = json.loads((root / 'docs/data/callbacks.json').read_text(encoding='utf-8'))
documented = {item['name'] for group in data['groups'] for item in group['items']}
by_name = {item['name']: item for group in data['groups'] for item in group['items']}
template = subprocess.check_output(['git', 'show', 'origin/main:docs/scripts/TemplateScript.lua'],
                                   cwd=root, text=True, encoding='utf-8')
template_functions = re.findall(r'(?m)^function\s+(\w+)\(([^)]*)\)', template)
missing_template = []
for name, args in template_functions:
    if name not in by_name or re.sub(r'\s+', '', by_name[name]['args']) != re.sub(r'\s+', '', args):
        missing_template.append(name)
if missing_template:
    raise SystemExit('Template callbacks missing or with different arguments: ' + ', '.join(missing_template))
print(f'All {len(template_functions)} TemplateScript.lua callbacks and argument lists are documented.')
result = subprocess.run(
    ['git', 'grep', '-n', '-E', r'callOn(Scripts|Luas|HScript|Stages)\(', data['commit'], '--', 'source'],
    cwd=root, text=True, encoding='utf-8', capture_output=True, check=True,
)
dispatch = re.compile(r'''callOn(?:Scripts|Luas|HScript|Stages)\(\s*['"]([\w]+)['"]''')
found = {match.group(1) for line in result.stdout.splitlines() if (match := dispatch.search(line))}
missing = sorted(found - documented)
if missing:
    raise SystemExit('Undocumented literal dispatch names: ' + ', '.join(missing))
print(f'All {len(found)} literal dispatch names are documented at {data["commit"][:8]}.')
global_data = json.loads((root / 'docs/data/global-callbacks.json').read_text(encoding='utf-8'))
if global_data['commit'] != data['commit']:
    raise SystemExit('Global and gameplay callbacks use different source commits')
global_names = {item['name'] for group in global_data['groups'] for item in group['items']}
global_result = subprocess.run(
    ['git', 'grep', '-n', 'callOnGlobalScript(', data['commit'], '--', 'source'],
    cwd=root, text=True, encoding='utf-8', capture_output=True, check=True,
)
global_dispatch = re.compile(r'''callOnGlobalScript\(\s*['"]([\w]+)['"]''')
global_found = {match.group(1) for line in global_result.stdout.splitlines() if (match := global_dispatch.search(line))}
missing_global = sorted(global_found - global_names)
if missing_global:
    raise SystemExit('Undocumented global dispatch names: ' + ', '.join(missing_global))
print(f'All {len(global_found)} literal global dispatch names are documented.')
print('This checks names only; dynamic dispatches, arguments and runtime behavior require separate review.')
