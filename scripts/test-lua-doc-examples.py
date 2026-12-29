"""Exercise documented Lua examples and the pinned loader in isolated LuaJIT.

Requires the optional Python package lupa. This is not an engine integration test:
the Haxe resolver and modchart manager are represented by controlled test doubles.
"""
import ast
import html
import json
import re
import subprocess
from pathlib import Path

from lupa.luajit21 import LuaRuntime

root = Path(__file__).resolve().parents[1]
guides = json.loads((root / 'docs/data/engine-guides.json').read_text(encoding='utf-8'))
commit = json.loads((root / 'docs/data/engine-api-index.json').read_text(encoding='utf-8'))['commit']
source = subprocess.check_output(
    ['git', 'show', f'{commit}:source/psychlua/backend/FunkinLua.hx'],
    cwd=root, text=True, encoding='utf-8',
)
block = source.split("var loader:String = ", 1)[1].split('\n\n\t\tvar status:', 1)[0]
parts = re.findall(r"'(?:\\.|[^'\\])*'", block)
loader = ''.join(ast.literal_eval(part) for part in parts)
if 'function requireComponent(id)' not in loader or 'function requireModifier(id)' not in loader:
    raise SystemExit('Could not extract the expected Lua loader from the pinned source')

def examples(slug):
    return [html.unescape(code) for body in guides[slug]['body']
            for code in re.findall(r'<pre><code>(.*?)</code></pre>', body, re.DOTALL)]

lua = LuaRuntime(unpack_returned_tuples=True)
globals_ = lua.globals()
globals_.__moduleInvalidId = 'invalid module ID'
globals_.__moduleCircularError = 'circular dependency'
globals_.__moduleResolveError = 'resolve failed'
module_examples = examples('lua-modules')
assert len(module_examples) >= 4
modules = {
    ('components', 'MathHelper'): module_examples[1],
    ('components', 'NilResult'): 'return nil',
    ('components', 'FalseResult'): 'return false',
    ('components', 'Circular'): "return requireComponent('Circular')",
    ('modifiers', 'MathHelper'): 'return 42',
}
calls = {}
def resolve(module_id, folder):
    key = (folder, module_id)
    calls[key] = calls.get(key, 0) + 1
    text = modules.get(key)
    return lua.table_from({'source': text, 'chunkName': '@' + module_id}) if text is not None else lua.table_from({'error': 'not found'})
globals_.__resolveModModule = resolve
lua.execute(loader)
lua.execute('messages = {}; function debugPrint(value) table.insert(messages, value) end')
lua.execute(module_examples[2])
globals_.onCreate()
assert globals_.messages[1] == 1
lua.execute(module_examples[3])
assert lua.eval("requireComponent('MathHelper').clamp01(-1)") == 0
assert calls[('components', 'MathHelper')] == 1
assert lua.eval("requireModifier('MathHelper')") == 42
assert lua.eval("requireComponent('NilResult')") is True
assert lua.eval("requireComponent('FalseResult')") is False
assert lua.eval("requireComponent('FalseResult')") is False
assert calls[('components', 'FalseResult')] == 1
ok, error = lua.eval("pcall(requireComponent, 'Circular')")
assert not ok and 'circular dependency' in str(error)
ok, error = lua.eval("pcall(requireComponent, 'Missing')")
assert not ok and 'not found' in str(error)

modifier = LuaRuntime(unpack_returned_tuples=True)
modifier.execute('''
registered = {}; scheduled = {}
function createModifier(name, options)
  registered.name = string.lower(name); registered.options = options; return true
end
function set(name, beat, value) scheduled.name = name; scheduled.beat = beat; scheduled.value = value end
''')
modifier.execute(examples('custom-modifiers')[0])
modifier.globals().onInitModchart()
assert modifier.eval('registered.name') == 'swayexample'
assert modifier.eval('scheduled.name') == 'swayexample'
assert modifier.eval('scheduled.beat') == 0 and modifier.eval('scheduled.value') == 1
assert modifier.eval("_G[registered.options.render]({x = 10}, {percent = 0.5}, registered.name).x") == 22

actor_source = subprocess.check_output(
    ['git', 'show', f'{commit}:source/psychlua/backend/actorframe/ActorFrameLuaPrelude.hx'],
    cwd=root, text=True, encoding='utf-8',
)
actor_block = actor_source.split('public static function prelude():String', 1)[1].split('].join(', 1)[0]
actor_prelude = '\n'.join(json.loads(match.group(1)) for line in actor_block.splitlines()
                          if (match := re.match(r'\s*("(?:\\.|[^"\\])*")\s*,?\s*$', line)))
assert 'function AF.load(spec, name)' in actor_prelude
actors = LuaRuntime(unpack_returned_tuples=True)
actors.execute('''
properties = {}
function _actorFrameCreate(kind, tag) properties[tag] = {kind = kind} end
function _actorFrameSet(tag, key, value) properties[tag][key] = value end
function _actorFrameGet(tag, key) return properties[tag][key] end
function _actorFrameDestroy(tag) properties[tag] = nil; return true end
''')
actors.execute(actor_prelude)
actors.execute(examples('actorframe')[0])
actors.globals().onCreatePost()
assert actors.eval("ActorFrame.get('demo'):GetChildAt(0).Name") == 'panel'
assert actors.eval("ActorFrame.get('demo'):GetChild('panel'):GetX()") == 300
assert actors.eval("ActorFrame.get('demo'):pause() == ActorFrame.get('demo')") is True
assert actors.eval("ActorFrame.destroy('demo')") is True

workflow = LuaRuntime(unpack_returned_tuples=True)
workflow.execute('''
objects = {}; timers = {}; tweens = {}
function makeLuaSprite(tag, image, x, y) objects[tag] = {x = x, y = y} end
function makeGraphic(tag, width, height, color) objects[tag].width = width end
function setObjectCamera(tag, camera) objects[tag].camera = camera end
function addLuaSprite(tag, front) objects[tag].front = front end
function setProperty(path, value) local tag, key = path:match('^([^%.]+)%.(.+)$'); objects[tag][key] = value end
function getProperty(path) local tag, key = path:match('^([^%.]+)%.(.+)$'); return objects[tag][key] end
function doTweenX(tag, object, target, duration, easing) tweens[tag] = {object, target, duration, easing} end
function runTimer(tag, duration, loops) timers[tag] = {duration, loops} end
''')
workflow_examples = examples('psych-lua-workflow')
workflow.execute(workflow_examples[0])
workflow.globals().onCreate()
workflow.execute(workflow_examples[1])
assert workflow.eval('objects.panel.x') == 120
workflow.execute(workflow_examples[2])
workflow.globals().onCreatePost()
assert workflow.eval("tweens.panelMove[4]") == 'linear'
workflow.globals().onTimerCompleted('hidePanel', 1, 0)
assert workflow.eval('objects.panel.visible') is False
callbacks = json.loads((root / 'docs/data/callbacks.json').read_text(encoding='utf-8'))
callback_examples = {item['name']: item['examples'][0]
                     for group in callbacks['groups'] for item in group['items'] if item.get('examples')}
callback_lua = LuaRuntime(unpack_returned_tuples=True)
callback_lua.execute('''
Function_Stop = 'stop'; Function_Continue = 'continue'; resumed = 0; timers = {}
function runTimer(tag, duration) timers[tag] = duration end
function startCountdown() resumed = resumed + 1 end
function debugPrint(value) lastMessage = value end
function getPropertyFromGroup(group, index, property) return 'sampleTexture' end
''')
callback_lua.execute(callback_examples['onStartCountdown'])
assert callback_lua.globals().onStartCountdown() == 'stop'
assert callback_lua.globals().onStartCountdown() == 'continue'
callback_lua.globals().onTimerCompleted('introDelay', 1, 0)
assert callback_lua.eval('resumed') == 1
callback_lua.execute(callback_examples['onSpawnNote'])
callback_lua.globals().onSpawnNote(0, 0, '', False, 0)
assert callback_lua.eval('lastMessage') == 'sampleTexture'
for callback in ('onEvent', 'onCountdownTick', 'goodNoteHit'):
    callback_lua.execute(callback_examples[callback])
print(f'LuaJIT examples, source loader and ActorFrame prelude passed at {commit[:8]} with test doubles; engine runtime not exercised.')
