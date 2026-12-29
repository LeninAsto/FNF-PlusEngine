"""Inventory literal Lua callback registrations from a local engine Git ref.

Usage: python scripts/inventory-engine-api.py [ref]
This is a source index, not a runtime compatibility test.
"""
import json
import re
import subprocess
import sys
from pathlib import Path

ref = sys.argv[1] if len(sys.argv) > 1 else 'origin/dev'

def git(*args):
    return subprocess.check_output(['git', *args], text=True, encoding='utf-8')

commit = git('rev-parse', ref).strip()
matches = git('grep', '-l', '-E', r'Lua_helper\.add_callback|addLocalCallback\(', commit, '--', 'source').splitlines()
binding_files = {'source/psychlua/backend/HScript.hx', 'source/scripting/ScriptGlobals.hx', 'source/scripting/hscript/HScript.hx'}
files = sorted({line.split(':', 1)[1] for line in matches} | binding_files)
lua_pattern = re.compile(r'''Lua_helper\.add_callback\s*\(\s*[^,]+\s*,\s*["']([^"']+)["']''')
local_callback_pattern = re.compile(r'''\b(?:funk\.)?addLocalCallback\s*\(\s*["']([^"']+)["']''')
hscript_pattern = re.compile(r'''(?<![.\w])set\s*\(\s*["']([^"']+)["']\s*,''')
items = []

def source_conditions(source):
    """Record textual Haxe preprocessor guards; these are not evaluated."""
    result, stack = {}, []
    for number, line in enumerate(source.splitlines(), 1):
        match = re.match(r'^\s*#(if|elseif|else|end)\b(.*)', line)
        if match:
            op, tail = match.group(1), match.group(2).strip()
            if op == 'if':
                if '#end' not in tail:
                    stack.append([tail, tail])
            elif op == 'elseif' and stack:
                previous = stack[-1][0]
                stack[-1] = [f'({previous}) || ({tail})', f'!({previous}) && ({tail})']
            elif op == 'else' and stack:
                stack[-1][1] = f'!({stack[-1][0]})'
            elif op == 'end' and stack:
                stack.pop()
        result[number] = [entry[1] for entry in stack]
    return result

def callback_declaration(source, start):
    """Extract an inline Haxe callback parameter list, or a named handler."""
    tail = source[start:]
    inline = re.match(r'\s*,\s*(?:function\s*)?\(', tail)
    if not inline:
        named = re.match(r'\s*,\s*([\w.]+(?:\(\))?)\s*\)', tail)
        return {'expression': named.group(1)} if named else {}
    pos = inline.end()
    depth = 1
    end = pos
    while end < len(tail) and depth:
        if tail[end] == '(':
            depth += 1
        elif tail[end] == ')':
            depth -= 1
        end += 1
    if depth:
        return {}
    if 'function' not in inline.group(0) and not re.match(r'\s*->', tail[end:]):
        return {}
    args = re.sub(r'\s+', ' ', tail[pos:end-1]).strip()
    result = re.match(r'\s*:\s*([\w.<>]+)', tail[end:])
    return {'haxeParameters': args, 'haxeReturn': result.group(1) if result else None}

for path in files:
    if not path.endswith('.hx'):
        continue
    source = git('show', f'{commit}:{path}')
    guards = source_conditions(source)
    for mechanism, pattern in [('Lua_helper.add_callback', lua_pattern), ('addLocalCallback', local_callback_pattern)]:
        for match in pattern.finditer(source):
            entry = {'name': match.group(1), 'kind': 'Lua registration', 'registration': mechanism, 'file': path, 'line': source.count('\n', 0, match.start()) + 1}
            entry['conditions'] = guards[entry['line']]
            entry.update(callback_declaration(source, match.end()))
            items.append(entry)
    if path in binding_files:
        for match in hscript_pattern.finditer(source):
            entry = {'name': match.group(1), 'kind': 'HScript literal set', 'file': path, 'line': source.count('\n', 0, match.start()) + 1}
            entry['conditions'] = guards[entry['line']]
            declaration = callback_declaration(source, match.end() - 1)
            if 'expression' in declaration:
                declaration['binding'] = declaration.pop('expression')
                binding = declaration['binding']
                if re.fullmatch(r'[A-Za-z_]\w*', binding):
                    definition = re.search(r'\bfunction\s+' + re.escape(binding) + r'\s*\(', source)
                    if definition:
                        declaration['bindingDefinitionLine'] = source.count('\n', 0, definition.start()) + 1
            entry.update(declaration)
            items.append(entry)

target = Path(__file__).resolve().parents[1] / 'docs/data/engine-api-index.json'
target.write_text(json.dumps({'commit': commit, 'scope': 'Literal Lua_helper.add_callback and addLocalCallback registrations across source and literal set calls in the two HScript hosts and ScriptGlobals. Conditions, dynamic registrations, types and runtime availability are not evaluated.', 'entries': items}, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
print(f'Indexed {len(items)} registrations from {len(files)} source paths at {commit[:8]}.')
