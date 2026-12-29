"""Check the documented NotITG fragment against the engine's source adapter.

Runs the real Haxe source with --interp; it does not compile or draw on a GPU.
"""
import html
import json
import re
import subprocess
import tempfile
from pathlib import Path

root = Path(__file__).resolve().parents[1]
guides = json.loads((root / 'docs/data/engine-guides.json').read_text(encoding='utf-8'))
commit = json.loads((root / 'docs/data/engine-api-index.json').read_text(encoding='utf-8'))['commit']
blocks = [html.unescape(code) for body in guides['shaders']['body']
          for code in re.findall(r'<pre><code>(.*?)</code></pre>', body, re.DOTALL)]
fragment = next(code for code in blocks if '#pragma notitg' in code)
source = subprocess.check_output(['git', 'show', f'{commit}:source/shaders/ShaderCompatibility.hx'],
                                 cwd=root, text=True, encoding='utf-8')
with tempfile.TemporaryDirectory(prefix='plus-doc-shader-') as temp:
    folder = Path(temp)
    (folder / 'shaders').mkdir()
    # The project-wide source/import.hx supplies this extension to engine files.
    (folder / 'import.hx').write_text('using StringTools;\n', encoding='utf-8')
    (folder / 'shaders/ShaderCompatibility.hx').write_text(source, encoding='utf-8')
    (folder / 'example.frag').write_text(fragment, encoding='utf-8')
    (folder / 'Main.hx').write_text('''
class Main {
    static function main() {
        var source = sys.io.File.getContent("example.frag");
        var adapted = shaders.ShaderCompatibility.adaptRuntimeShaderCode(source, "invertExample", "fragment");
        for (expected in ["#pragma header", "bitmap", "openfl_TextureCoordv", "flixel_texture2D"]) {
            if (adapted.indexOf(expected) < 0) throw "Missing adapter output: " + expected;
        }
        if (adapted.indexOf("#pragma notitg") >= 0) throw "Dialect pragma was not removed";
        Sys.println("NotITG example passed source adapter checks; GPU compilation not tested.");
    }
}
''', encoding='utf-8')
    subprocess.run(['haxe', '-cp', '.', '-main', 'Main', '--interp'], cwd=folder, check=True)
