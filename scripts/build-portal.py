"""Generate the localized static portal; English guide content is the source."""
import json
import re
import sys
from html import escape
from html.parser import HTMLParser
from pathlib import Path

root = Path(__file__).resolve().parents[1] / 'docs'
check_only = '--check' in sys.argv[1:]
outdated = []

def unique_object(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f'Duplicate JSON key: {key}')
        result[key] = value
    return result

def read_json(name):
    return json.loads((root / 'data' / name).read_text(encoding='utf-8'), object_pairs_hook=unique_object)

content = read_json('portal.json')
extra_guides = read_json('engine-guides.json')
if set(content['guides']) & set(extra_guides):
    raise ValueError('Guide slugs must be unique across source files')
content['guides'].update(extra_guides)
reference_data = read_json('reference-content.json')
inventory = read_json('engine-api-index.json')
reviewed_api = read_json('reviewed-api.json')
callbacks = read_json('callbacks.json')
global_callbacks = read_json('global-callbacks.json')
hscript_imports = read_json('hscript-imports.json')
psych_compatibility = read_json('psych-compatibility.json')
modifiers = read_json('modifiers-index.json')
modifier_notes = read_json('modifier-notes.json')
parameter_notes = read_json('parameter-notes.json')
lua_variables = read_json('lua-variables.json')
if any(commit != inventory['commit'] for commit in
       (reviewed_api.get('_commit'), callbacks.get('commit'), global_callbacks.get('commit'), content.get('sourceCommit'), hscript_imports.get('commit'), psych_compatibility.get('commit'), modifiers.get('commit'), modifier_notes.get('commit'))):
    raise ValueError('Source inventory, reviewed notes, callbacks and guides must target the same commit')

def parameter_count(parameters):
    """Count top-level arguments without splitting Haxe generic parameters."""
    if not parameters.strip():
        return 0
    count, depth, quote = 1, 0, None
    for char in parameters:
        if quote:
            if char == quote:
                quote = None
        elif char in ('"', "'"):
            quote = char
        elif char in '([{<':
            depth += 1
        elif char in ')]}>':
            depth -= 1
        elif char == ',' and depth == 0:
            count += 1
    return count

for category in reference_data['psych']:
    for item in category.get('functions', []):
        name = item['name']
        signature = re.search(r'\((.*?)\)', item.get('signature', ''))
        matches = [entry for entry in inventory['entries'] if entry['kind'] == 'Lua registration' and entry['name'] == name]
        if signature and len(matches) == 1 and 'haxeParameters' in matches[0]:
            if parameter_count(signature.group(1)) != parameter_count(matches[0]['haxeParameters']) and name not in psych_compatibility['entries']:
                raise ValueError(f'Unreviewed imported signature argument-count difference: {name}')

def url(lang, path=''):
    return ('/es/' if lang == 'es' else '/') + path

def legacy(lang, path=''):
    return ('/old/es/' if lang == 'es' else '/old/') + path

def write(path, text):
    if check_only:
        if not path.exists() or path.read_text(encoding='utf-8') != text:
            outdated.append(str(path.relative_to(root)))
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding='utf-8')

class GuideText(HTMLParser):
    def __init__(self):
        super().__init__()
        self.parts = []

    def handle_data(self, data):
        self.parts.append(data)

def guide_index():
    items = []
    for slug, guide in content['guides'].items():
        text = GuideText()
        text.feed(' '.join(guide['body'] + guide.get('body_es', [])))
        items.append({'route': 'guide/' + slug + '/', 'name': guide['title'],
                      'name_es': guide['nav']['es'], 'text': ' '.join(text.parts)})
    write(root / 'data' / 'guide-search-index.json', json.dumps(items, ensure_ascii=False, indent=2) + '\n')

guide_index()

def shell(lang, title, main, other):
    t = content['ui'][lang]
    return f'''<!doctype html>
<html lang="{lang}"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>{escape(title)} · Plus Engine</title><meta name="description" content="Plus Engine documentation and modding guides.">
<link rel="icon" href="/assets/favicon.ico"><link rel="stylesheet" href="/assets/portal.css?v=8"><script defer src="/assets/portal.js?v=4"></script></head>
<body class="portal"{' data-portal-home' if title in ('Home', 'Inicio') else ''}><a class="skip-link" href="#main">{t['skip']}</a><header class="header"><div class="wrap header-inner">
<a class="brand-new" href="{url(lang)}"><img src="/assets/pluslogo.png" alt=""><span>PLUS ENGINE <small class="brand-version">1.3</small></span></a>
<nav class="nav-new" aria-label="{t['navigation']}"><a href="{url(lang, 'guide/first-mod/')}">{t['guides']}</a><a href="{url(lang, 'guide/build-overview/')}">{'Compilar' if lang == 'es' else 'Build'}</a><a href="{url(lang, 'reference/')}">{t['api']}</a><a href="{url(lang, 'community/')}">{t['community']}</a><a href="{other}" lang="{'es' if lang == 'en' else 'en'}">{t['language']}</a><a class="nav-button" href="https://github.com/LeninAsto/FNF-PlusEngine">GitHub ↗</a></nav><form class="global-search" action="{url(lang, 'reference/')}" method="get" role="search"><label class="sr-only" for="global-search">{'Buscar documentación' if lang == 'es' else 'Search documentation'}</label><input id="global-search" name="q" type="search" placeholder="{'Buscar...' if lang == 'es' else 'Search...'}"><button type="submit">{'Buscar' if lang == 'es' else 'Search'}</button></form></div></header>
{main}<footer class="footer-new"><div class="wrap footer-row"><div><strong>PLUS ENGINE</strong><br>{t['footer']}</div><div class="footer-links"><a href="{url(lang, 'guide/first-mod/')}">{t['guides']}</a><a href="{url(lang, 'reference/')}">{t['api']}</a><a href="https://github.com/LeninAsto/FNF-PlusEngine">GitHub ↗</a></div></div></footer></body></html>'''

def card(num, title, desc, link, href):
    return f'<a class="card-new" href="{href}"><span class="card-no">{num}</span><h3>{title}</h3><p>{desc}</p><span class="card-arrow">{link} →</span></a>'

def home(lang):
    t = content['ui'][lang]
    paths = ['#about', url(lang, 'guide/first-mod/'), url(lang, 'reference/')]
    cards = ''.join(card(f'0{i+1}', *c, paths[i]) for i, c in enumerate(t['cards']))
    refs = ''.join(card(f'0{i+1}', *c, href) for i, (c, href) in enumerate(zip(t['refs'], [url(lang, 'reference/#psych-api'), url(lang, 'reference/#plus-api'), url(lang, 'community/')])))
    features = ''.join(f'<div class="feature"><h3>{a}</h3><p>{b}</p></div>' for a, b in t['features'])
    main = f'''<main id="main"><section class="hero"><div class="wrap hero-grid"><div class="hero-copy"><div class="eyebrow-new">{t['eyebrow']}</div><h1>{t['headline']} <span>{t['headline_accent']}</span></h1><p class="lead">{t['intro']}</p><div class="actions"><a class="button primary" href="{url(lang, 'guide/first-mod/')}">{t['start']} →</a><a class="button secondary" href="#about">{t['explore']}</a></div></div><div class="visual"><img src="/assets/pluslogo.png" alt="Plus Engine"></div></div></section>
<section class="section"><div class="wrap"><div class="section-head"><div><div class="eyebrow-new">{t['section']}</div><h2>{t['heading']}</h2></div><p>{t['section_desc']}</p></div><div class="cards">{cards}</div></div></section>
<section class="section" id="about"><div class="wrap"><div class="eyebrow-new">{t['about']}</div><h2>{t['about_title']}</h2><div class="features">{features}</div></div></section>
<section class="section"><div class="wrap"><div class="section-head"><div><div class="eyebrow-new">{t['ref']}</div><h2>{t['ref_title']}</h2></div><p>{t['ref_desc']}</p></div><div class="cards">{refs}</div></div></section></main>'''
    return shell(lang, 'Home' if lang == 'en' else 'Inicio', main, '/es/' if lang == 'en' else '/')

def sidebar(lang, current):
    t = content['ui'][lang]
    grouped = {}
    for slug, guide in content['guides'].items():
        category = guide.get('group', 'start')
        grouped.setdefault(category, []).append((slug, guide))
    labels = {'start': ('Getting started', 'Primeros pasos'), 'content': ('Creating content', 'Crear contenido'), 'scripting': ('Scripting', 'Scripting'), 'build': ('Building from source', 'Compilación'), 'advanced': ('Advanced topics', 'Temas avanzados')}
    sections = []
    for category in ['start', 'content', 'scripting', 'advanced', 'build'] + [key for key in grouped if key not in ('start', 'content', 'scripting', 'advanced', 'build')]:
        group = grouped.get(category, [])
        if not group:
            continue
        label = labels.get(category, (category, category))[lang == 'es']
        links = ''.join(f'<a class="{"current" if current == slug else ""}" {"aria-current=page" if current == slug else ""} href="{url(lang, "guide/" + slug + "/")}">{escape(g["nav"][lang])}</a>' for slug, g in group)
        opened = ' open' if any(current == slug for slug, _ in group) else ''
        sections.append(f'<details class="sidebar-section"{opened}><summary>{escape(label)} <span>{len(group)}</span></summary><div class="sidebar-links">{links}</div></details>')
    return f'<aside class="doc-sidebar"><div class="sidebar-title">{t["guide_label"]}</div>{"".join(sections)}<details class="sidebar-section"{" open" if current == "reference" else ""}><summary>{t["in_site"]}</summary><div class="sidebar-links"><a href="{url(lang, "reference/")}">{t["api"]}</a><a href="{url(lang, "community/")}">{t["community"]}</a></div></details></aside>'

def guide(lang, slug, guide):
    t = content['ui'][lang]
    fallback = lang == 'es' and not guide.get('body_es')
    notice = f'<div class="notice"><p>{t["translation_notice"]}</p></div>' if fallback else ''
    title = guide.get('title_es', guide['title']) if lang == 'es' else guide['title']
    body = ''.join(guide['body_es'] if lang == 'es' and guide.get('body_es') else guide['body'])
    body = body.replace('href="/plus/pages/', f'href="{url(lang, "reference/plus/")}')
    body = body.replace('href="/psych/"', f'href="{url(lang, "reference/#psych-api")}"')
    body = body.replace('href="/plus/"', f'href="{url(lang, "reference/#plus-api")}"')
    body_lang = 'en' if fallback else lang
    main = f'<main id="main" class="wrap doc-layout">{sidebar(lang, slug)}<article class="doc-content"><div class="meta-new">{t["guide_label"]}</div>{notice}<div lang="{body_lang}"><h1>{title}</h1>{body}</div></article></main>'
    return shell(lang, title, main, url('es' if lang == 'en' else 'en', 'guide/' + slug + '/'))

def community(lang):
    es = lang == 'es'
    title = 'Comunidad' if es else 'Community'
    eyebrow = 'DIRECTORIO DE LA COMUNIDAD' if es else 'COMMUNITY DIRECTORY'
    heading = 'Creadores y ports' if es else 'Creators and ports'
    description = 'Explora los creadores de ports para Psych Engine y sus videos.' if es else 'Explore creators who publish Psych Engine ports and their videos.'
    porter = 'Creador' if es else 'Creator'
    all_porters = 'Todos los creadores' if es else 'All creators'
    order = 'Orden' if es else 'Order'
    recent = 'Mas recientes' if es else 'Most recent'
    popular = 'Mas populares' if es else 'Most popular'
    loading = 'Cargando videos...' if es else 'Loading videos...'
    more = 'Cargar 10 mas' if es else 'Load 10 more'
    note_title = 'Sobre este directorio' if es else 'About this directory'
    note = 'Los enlaces llevan a los canales y videos originales. Consulta las instrucciones de cada creador para instalar sus ports.' if es else 'Links lead to the original channels and videos. Follow each creator’s installation instructions for their ports.'
    main = f'''<main id="main" class="community-new wrap"><section class="community-hero" id="communityHero"><div><div class="eyebrow-new" id="communityHeroEyebrow">{eyebrow}</div><h1 id="communityHeroTitle">{heading}</h1><p class="lead" id="communityHeroDescription">{description}</p><a id="communityHeroLink" class="button secondary" href="#" target="_blank" rel="noreferrer" hidden> {'Abrir canal' if es else 'Open channel'} ↗</a></div><img id="communityHeroImage" src="/assets/pluslogo.png" alt="Plus Engine"></section><div class="community-toolbar"><label>{porter}<select id="porterFilter"><option value="">{all_porters}</option></select></label><label>{order}<select id="videoSort"><option value="recent">{recent}</option><option value="popular">{popular}</option></select></label><span id="portsStatus" aria-live="polite">{loading}</span></div><section id="portsGrid" class="community-grid" aria-live="polite"></section><div class="community-more"><button id="loadMorePorts" class="button primary" type="button">{more}</button></div><section class="community-note"><h2>{note_title}</h2><p>{note}</p></section></main><script defer src="/assets/portal-community.js?v=1"></script>'''
    return shell(lang, title, main, url('en' if es else 'es', 'community/'))

def reference(lang):
    t = content['ui'][lang]
    psych_links = ''.join(f'<li><a href="{url(lang, "reference/psych/" + c["id"] + "/")}">{escape(c["title"])}</a></li>' for c in reference_data['psych'])
    plus_links = ''.join(f'<li><a href="{url(lang, "reference/plus/" + key + "/")}">{escape(page.get(lang, page.get("en", {})).get("title", key))}</a></li>' for key, page in reference_data['plus']['pages'].items())
    source_links = ''.join(f'<li><a href="{url(lang, "reference/source/" + source_slug(path) + "/")}">{escape(path)}</a> <small>({len(entries)})</small></li>' for path, entries in sources().items())
    main = f'''<main id="main" class="wrap doc-layout">{sidebar(lang, 'reference')}<article class="doc-content"><div class="meta-new">API / REFERENCE</div><h1>{t['search_title']}</h1><p class="lead">{t['search_intro']}</p><label for="reference-search">{t['search_label']}</label><input class="search-box" id="reference-search" type="search" placeholder="makeLuaSprite, video, set..." autocomplete="off"><p id="search-status" aria-live="polite"></p><div id="search-results" class="results-list"></div><div class="notice"><p>{t['search_notice']}</p></div><h2>Gameplay callbacks</h2><p>When scripts are called, common arguments and lifecycle notes.</p><p><a href="{url(lang, 'reference/callbacks/')}">Browse the callback reference →</a></p><h2 id="psych-api">Psych Lua API</h2><p>Descriptions inherited from the Psych reference; verify behavior against the selected Plus version.</p><p><a href="{url(lang, 'reference/variables/')}">Lua variables</a> · <a href="{url(lang, 'reference/snippets/')}">External examples</a></p><ul class="reference-links">{psych_links}</ul><h2 id="plus-api">Plus API</h2><ul class="reference-links">{plus_links}</ul><h2>Source inventory</h2><p>Browse registered functions, values and classes by source file.</p><ul class="reference-links">{source_links}</ul><p>See also the <a href="{legacy(lang, 'psych/')}">archived reference</a> and its <a href="/old/">original site</a>.</p></article></main><script defer src="/assets/portal-search.js?v=6"></script>'''
    main = main.replace('<h2>Source inventory</h2>', f'<h2>Global HScript callbacks</h2><p>State, substate and transition hooks for a launched mod.</p><p><a href="{url(lang, "reference/global-callbacks/")}">Browse global callbacks →</a></p><h2>HScript types</h2><p>Declared global imports for the hxscript host, with target conditions and source links.</p><p><a href="{url(lang, "reference/hscript-types/")}">Browse hxscript type imports →</a></p><h2>Source inventory</h2>')
    return shell(lang, t['search_title'], main, url('es' if lang == 'en' else 'en', 'reference/'))

def source_slug(path):
    return path.removeprefix('source/').removesuffix('.hx').replace('/', '-').lower()

def sources():
    grouped = {}
    for item in inventory['entries']:
        grouped.setdefault(item['file'], []).append(item)
    return dict(sorted(grouped.items()))

def translated(value, lang):
    if isinstance(value, dict):
        return value.get(lang) or value.get('en') or ''
    return value or ''

def api_card(entry, lang, signature_label='Imported signature:', preferred_source=None):
    if isinstance(entry, str):
        entry = {'name': entry}
    name = entry.get('name') or translated(entry.get('title'), lang)
    if not name:
        return ''
    signature = entry.get('signature')
    description = translated(entry.get(lang) or entry.get('description'), lang)
    params = entry.get('params') or entry.get('parameters') or []
    if isinstance(params, dict):
        params = [params]
    modchart_params = {
        'addModifier': [('name', 'Modifier class or recognized value name.'), ('field', 'Playfield index or name; defaults to all.'), ('beat', 'Optional beat at which to add the modifier.')],
        'set': [('nameOrMods', 'Modifier name or table mapping names to values.'), ('beat', 'Beat at which the value is assigned.'), ('value', 'Target value for the single-name form.'), ('player', 'Player index; -1 selects all players.'), ('field', 'Playfield index or name; -1 selects all fields.')],
        'ease': [('nameOrMods', 'Modifier name or table mapping names to values.'), ('beat', 'Starting beat.'), ('length', 'Duration in beats.'), ('value', 'Target value for the single-name form.'), ('easeName', 'Easing name, such as linear.'), ('player', 'Player index; -1 selects all players.'), ('field', 'Playfield index or name; -1 selects all fields.')],
    }
    if preferred_source == 'source/psychlua/ModchartFunctions.hx' and name in modchart_params:
        params = [{'name': key, 'description': description} for key, description in modchart_params[name]]
    examples = entry.get('examples') or []
    if not examples:
        examples = {
            'addModifier': ["addModifier('drunk')"],
            'set': ["set('drunk', 0, 1)"],
            'ease': ["ease('drunk', 16, 4, 0, 'linear')"],
            'setPercent': ["setPercent('drunkSpeed', 0.5)"],
            'getPercent': ["local value = getPercent('drunk', 0)"],
        }.get(name, []) if signature_label == 'Imported signature:' else []
    aliases = entry.get('aliases') or []
    def param_line(p):
        if not isinstance(p, dict): return ''
        typ = f' <code>{escape(str(p.get("type", "")))}</code>' if p.get('type') else ''
        desc = translated(p.get('description'), lang)
        if 'Parameter used by this callback' in desc or 'Parametro usado por este callback' in desc:
            param = p.get('name', '')
            if param == 'name':
                desc = 'Modifier or playfield identifier, according to the operation.'
            elif param == 'value':
                desc = 'Value assigned or added by this operation.'
            else:
                desc = parameter_notes.get(param, '')
        return f'<li><strong>{escape(str(p.get("name", "")))}</strong>{typ} — {escape(str(desc))}</li>'
    def example_block(x):
        code = x.get('code', '') if isinstance(x, dict) else x
        detail = translated(x.get('description'), lang) if isinstance(x, dict) else ''
        return f'<pre><code>{escape(str(code))}</code></pre>' + (f'<p>{escape(str(detail))}</p>' if detail else '')
    param_html = '<h3>Parameters</h3><ul>' + ''.join(map(param_line, params)) + '</ul>' if params else ''
    example_html = '<h3>Examples</h3>' + ''.join(map(example_block, examples)) if examples else ''
    alias_html = '<p>Aliases: <code>' + escape(', '.join(aliases)) + '</code></p>' if aliases else ''
    matches = [item for item in inventory['entries'] if item['kind'] == 'Lua registration' and item['name'] == name]
    matches_html = ''
    reviewed_notes = []
    if matches:
        links = []
        for item in matches:
            path = f'reference/source/{source_slug(item["file"])}/#{name}-{item["line"]}'
            declared = ''
            if 'haxeParameters' in item:
                sig = name + '(' + item['haxeParameters'] + ')' + (':' + item['haxeReturn'] if item.get('haxeReturn') else '')
                declared = f'<br><code>{escape(sig)}</code>'
            elif item.get('expression'):
                declared = f'<br>Registered expression: <code>{escape(item["expression"])}</code>'
            links.append(f'<li><a href="{escape(url(lang, path), quote=True)}">{escape(item["file"])}:{item["line"]}</a>{declared}</li>')
            note = reviewed_api.get(item['file'], {}).get(name)
            if note and note not in reviewed_notes:
                reviewed_notes.append(note)
        matches_html = '<details class="source-match"><summary>Source registrations in reviewed build</summary><ul>' + ''.join(links) + '</ul></details>'
    elif signature and signature_label == 'Imported signature:':
        matches_html = '<p class="source-unmatched">No matching literal registration was found in the source index. It may be dynamically registered, unavailable, renamed, or absent from the indexed source.</p>'
    reviewed_html = ''.join(f'<p>{escape(note)}</p>' for note in reviewed_notes)
    source_signature = ''
    preferred_matches = [item for item in matches if item['file'] == preferred_source] if preferred_source else matches
    if len(preferred_matches) == 1 and 'haxeParameters' in preferred_matches[0]:
        item = preferred_matches[0]
        declared = name + '(' + item['haxeParameters'] + ')' + (':' + item['haxeReturn'] if item.get('haxeReturn') else '')
        source_signature = f'<p>Signature:</p><pre><code>{escape(declared)}</code></pre>'
    imported = (f'<p>{escape(signature_label)}</p><pre><code>{escape(signature)}</code></pre>' if signature and not source_signature else '') + (f'<p>{escape(str(description))}</p>' if description and not reviewed_notes else '') + alias_html + param_html + example_html
    difference = psych_compatibility['entries'].get(name) if signature_label == 'Imported signature:' else None
    if difference:
        if preferred_source == 'source/psychlua/ModchartFunctions.hx' and name in modchart_params:
            imported = param_html + example_html
        else:
            imported = f'<details class="source-match"><summary>Archived reference (differs from this source)</summary>{imported}</details>'
    warning = f'<div class="notice"><p><strong>Compatibility difference:</strong> {escape(difference)}</p></div>' if difference else ''
    return f'<section class="api-card" id="{escape(name, quote=True)}"><h2>{escape(name)}</h2>' + source_signature + warning + reviewed_html + imported + matches_html + '</section>'

def api_page(lang, family, slug, data):
    if family == 'plus' and slug == 'modifiers':
        return modifier_page(lang)
    if family == 'plus' and slug == 'variables':
        return plus_variables_page(lang)
    title = data.get('title') if family == 'psych' else data.get(lang, data.get('en', {})).get('title', slug)
    intro = data.get('description', '') if family == 'psych' else translated(data.get(lang, data.get('en', {})).get('intro', ''), lang)
    groups = []
    if family == 'psych':
        groups = data.get('functions', [])
    else:
        groups.extend(data.get('functions', [])); groups.extend(data.get('variables', [])); groups.extend(data.get('items', []))
        for group in data.get('groups', []):
            groups.extend(group.get('functions', [])); groups.extend(group.get('items', []))
    preferred = 'source/psychlua/ModchartFunctions.hx' if family == 'plus' and slug == 'modchart' else None
    cards = ''.join(api_card(item, lang, preferred_source=preferred) for item in groups)
    archive_notice = 'Psych reference attribution and license.'
    translation = f'<div class="notice"><p>{content["ui"][lang]["translation_notice"]}</p></div>' if lang == 'es' else ''
    guide_link = f'<p><a href="{url(lang, "guide/gdi-effects/")}">Available effects and examples →</a></p>' if family == 'plus' and slug == 'gdi' else ''
    article = f'<main id="main" class="wrap doc-layout">{sidebar(lang, "reference")}<article class="doc-content"><div class="meta-new">API / {escape(family.upper())}</div>{translation}<div lang="{"en" if family == "psych" else lang}"><h1>{escape(str(title))}</h1><p class="lead">{escape(str(intro))}</p><p><a href="{url(lang, "reference/")}">← API index</a> · <a href="/licenses/psychengine.lua-GPL-3.0.txt">{archive_notice}</a></p>{guide_link}{cards}</div></article></main>'
    return shell(lang, str(title), article, url('es' if lang == 'en' else 'en', f'reference/{family}/{slug}/'))

def plus_variables_page(lang):
    translation = f'<div class="notice"><p>{content["ui"][lang]["translation_notice"]}</p></div>' if lang == 'es' else ''
    body = f'''<main id="main" class="wrap doc-layout">{sidebar(lang, "reference")}<article class="doc-content"><div class="meta-new">API / LUA</div>{translation}<div lang="en"><h1>Variables and context</h1><p class="lead">Choose the right way to access a value: a Lua global, a property on an object, or a function argument.</p>
<h2>Lua globals</h2><p>Globals are supplied to the script by its host. For example, <code>PlusVersion</code> identifies the engine version and <code>inPlayState</code> indicates whether the script has a gameplay context. Their availability and update timing depend on the host.</p><pre><code>function onCreatePost()
    if inPlayState then
        debugPrint('Plus Engine: ' .. tostring(PlusVersion))
    end
end</code></pre><p>Browse the <a href="{url(lang, 'reference/variables/')}">Lua global reference</a> for timing, gameplay and preference variables.</p>
<h2>Object properties</h2><p><code>x</code>, <code>y</code>, <code>alpha</code> and <code>scale.x</code> are properties of a particular sprite; they are not standalone globals. Use the sprite tag and a property path.</p><pre><code>setProperty('panel.x', 160)
setProperty('panel.alpha', 0.8)</code></pre><p>See <a href="{url(lang, 'guide/sprite-properties/')}">sprite properties</a> for a complete setup example.</p>
<h2>Function arguments</h2><p><code>beat</code>, <code>field</code>, <code>player</code> and <code>value</code> describe arguments passed to modchart functions. Their meaning depends on the function; they are not automatically defined as globals.</p><pre><code>set('drunk', 0, 1)
ease('drunk', 16, 4, 0, 'linear')</code></pre><p>Read the <a href="{url(lang, 'reference/plus/modchart/')}">modchart function reference</a> and the <a href="{url(lang, 'reference/plus/modifiers/')}">modifier families</a> for arguments and values.</p>
<h2>Modifier callback parameters</h2><p>Custom Lua modifiers receive a <code>params</code> table. For example, <code>params.player</code> identifies the player and <code>params.percent</code> is the current modifier value. These fields exist inside the callback, rather than as universal globals. See <a href="{url(lang, 'guide/custom-modifiers/')}">custom modifiers</a>.</p></div></article></main>'''
    return shell(lang, 'Variables and context', body, url('es' if lang == 'en' else 'en', 'reference/plus/variables/'))

def modifier_page(lang):
    commit = modifiers['commit']
    cards = []
    for item in modifiers['classes']:
        name = item['name']
        source = f'https://github.com/LeninAsto/FNF-PlusEngine/blob/{commit}/{item["file"]}'
        note = modifier_notes['classes'].get(name, {})
        description = note.get('description')
        # Older descriptions are not authoritative: only use source-reviewed notes.
        details = f'<p>{escape(description)}</p>' if description else '<p>Modifier class discovered in the engine source. See its implementation for behavior and availability.</p>'
        if item.get('parent') and item['parent'] != 'Modifier':
            details += f'<p>Extends <a href="#{escape(item["parent"], quote=True)}"><code>{escape(item["parent"])}</code></a>; inherited behavior and values may apply.</p>'
        keys = []
        for key in item['keys']:
            explanation = note.get('keys', {}).get(key['name'].lower(), '')
            explain_html = f' — {escape(explanation)}' if explanation else ''
            keys.append(f'<li id="{escape(name, quote=True)}-{escape(key["name"], quote=True)}"><a href="{source}#L{key["line"]}"><code>{escape(key["name"])}</code></a>{explain_html}</li>')
        if keys:
            details += '<h3>Values read or initialized by this class</h3><ul class="modifier-values">' + ''.join(keys) + '</ul>'
        expanded = []
        for key in note.get('expandedKeys', []):
            expanded.append(f'<li id="{escape(name, quote=True)}-{escape(key["name"], quote=True)}"><a href="{source}#L{key["line"]}"><code>{escape(key["name"])}</code></a> — {escape(key["description"])}</li>')
        if expanded:
            details += '<h3>Generated values</h3><ul class="modifier-values">' + ''.join(expanded) + '</ul>'
        if note.get('patterns'):
            details += '<h3>Families and behavior</h3><ul>' + ''.join(f'<li>{escape(text)}</li>' for text in note['patterns']) + '</ul>'
        if item['dynamic']:
            dynamic = ''.join(f'<li><a href="{source}#L{x["line"]}">Line {x["line"]}</a> <code>{escape(x["source"])}</code></li>' for x in item['dynamic'])
            details += '<details class="source-match"><summary>Generated value patterns in source</summary><p>These are Haxe source expressions, not Lua calls. Expand the linked implementation to determine the exact generated names.</p><ul>' + dynamic + '</ul></details>'
        if note.get('example'):
            details += '<h3>Lua example</h3><pre><code>' + escape(note['example']) + '</code></pre>'
        cards.append(f'<section class="api-card modifier-card" id="{escape(name, quote=True)}"><h2>{escape(name)}</h2><p class="modifier-kind">PARENT CLASS</p>{details}<p><a href="{source}">View {escape(name)} source ↗</a></p></section>')
    translation = f'<div class="notice"><p>{content["ui"][lang]["translation_notice"]}</p></div>' if lang == 'es' else ''
    intro = '''<h2>Write a timeline</h2><p>Register the parent class and schedule its values in <code>onInitModchart()</code>. Values use the engine's raw units: <code>1</code> is commonly full strength; do not assume Mirin's percentage scale for every modifier.</p><pre><code>function onInitModchart()
    addModifier('drunk')
    set('drunk', 0, 1)
    set('drunkSpeed', 0, 0.5)
    ease('drunk', 16, 4, 0, 'linear')
end</code></pre><p>Plus uses <code>set(name, beat, value, player, field)</code> and <code>ease(name, beat, length, value, easeName, player, field)</code>. Mirin's <code>set {beat, percent, 'mod'}</code> and <code>ease {beat, length, easeFunction, percent, 'mod'}</code> use a different argument layout and are not interchangeable without a compatible adapter. Check the <a href="https://github.com/LeninAsto/FNF-PlusEngine/blob/afbae0d672e1efab0e02530fe2483bd2c35d3b79/source/psychlua/ModchartFunctions.hx">Plus Lua bridge</a> and the <a href="https://github.com/XeroOl/mirin-template/wiki/Mirin-Template-Reference">Mirin reference</a>.</p>'''
    family_links = ''.join(f'<li><a href="#{escape(item["name"], quote=True)}">{escape(item["name"])}</a></li>' for item in modifiers['classes'])
    body = f'''<main id="main" class="wrap doc-layout">{sidebar(lang, "reference")}<article class="doc-content"><div class="meta-new">API / MODCHART</div>{translation}<div lang="en"><h1>Modifier families</h1><p class="lead">Find a parent modifier and the values its source reads or initializes.</p><div class="notice"><p>Values are grouped by the classes that use them. Compile flags and script context affect availability; a value is not necessarily an independent modifier class.</p></div>{intro}<h2>Parent classes</h2><p>Some keys control several classes, and classes may initialize or read shared values. Follow each source link for precedence and defaults.</p><details class="source-match"><summary>Browse {len(modifiers['classes'])} parent classes</summary><ul class="modifier-values">{family_links}</ul></details>{"".join(cards)}</div></article></main>'''
    return shell(lang, 'Modifier families', body, url('es' if lang == 'en' else 'en', 'reference/plus/modifiers/'))

def source_page(lang, path, items):
    commit = inventory['commit']
    cards = []
    for item in items:
        name, line = item['name'], item['line']
        link = f'https://github.com/LeninAsto/FNF-PlusEngine/blob/{commit}/{path}#L{line}'
        declaration = ''
        if 'haxeParameters' in item:
            declaration = f'<pre><code>{escape(name)}({escape(item["haxeParameters"])})' + (f':{escape(item["haxeReturn"])}' if item.get('haxeReturn') else '') + '</code></pre>'
        elif item.get('expression'):
            declaration = f'<p>Registered expression: <code>{escape(item["expression"])}</code></p>'
        elif item.get('binding'):
            declaration = f'<p>Bound expression: <code>{escape(item["binding"])}</code></p>'
            if item.get('bindingDefinitionLine'):
                target = f'https://github.com/LeninAsto/FNF-PlusEngine/blob/{commit}/{path}#L{item["bindingDefinitionLine"]}'
                declaration += f'<p><a href="{target}">View bound method definition ↗</a></p>'
        note = reviewed_api.get(path, {}).get(name)
        reviewed = f'<p>{escape(note)}</p>' if note else ''
        guards = item.get('conditions', [])
        condition = f'<p>Source conditions: <code>{escape(" && ".join(guards))}</code></p>' if guards else ''
        cards.append(f'<section class="api-card" id="{escape(name, quote=True)}-{line}"><h2>{escape(name)}</h2><p>{escape(item["kind"])}</p>{reviewed}{condition}{declaration}<p><a href="{link}">View source, line {line} ↗</a></p></section>')
    translation = f'<div class="notice"><p>{content["ui"][lang]["translation_notice"]}</p></div>' if lang == 'es' else ''
    body = f'<main id="main" class="wrap doc-layout">{sidebar(lang, "reference")}<article class="doc-content"><div class="meta-new">API / SOURCE INVENTORY</div>{translation}<div lang="en"><h1>{escape(path)}</h1><p class="lead">Registered functions, values and classes.</p><div class="notice"><p>Generated from source, not verified at runtime. Inline declarations use Haxe types; availability, defaults, return behavior and context must be checked in the linked implementation. Registrations and HScript set entries can refer to values or classes rather than callable functions.</p></div><p><a href="{url(lang, "reference/")}">← API index</a></p>{"".join(cards)}</div></article></main>'
    return shell(lang, path, body, url('es' if lang == 'en' else 'en', 'reference/source/' + source_slug(path) + '/'))

def callback_page(lang):
    sections = []
    for group in callbacks['groups']:
        sections.append(f'<h2>{escape(group["title"])}</h2>')
        for item in group['items']:
            scope = item.get('scope', 'Lua')
            entry = {'name': item['name'], 'signature': item['name'] + '(' + item['args'] + ')', 'description': item['description'], 'params': item.get('params', []), 'examples': item.get('examples', [])}
            sections.append(api_card(entry, lang, scope + ' callback:'))
            if item.get('templateLine'):
                template_link = f'https://github.com/LeninAsto/FNF-PlusEngine/blob/main/docs/scripts/TemplateScript.lua#L{item["templateLine"]}'
                sections.append(f'<p><a href="{template_link}">View in TemplateScript.lua ↗</a></p>')
            if item.get('source'):
                source_link = f'https://github.com/LeninAsto/FNF-PlusEngine/blob/{callbacks["commit"]}/{item["source"]}'
                sections.append(f'<p><a href="{escape(source_link, quote=True)}">View dispatch in source ↗</a></p>')
    source = 'https://github.com/LeninAsto/FNF-PlusEngine/blob/main/docs/scripts/TemplateScript.lua'
    translation = f'<div class="notice"><p>{content["ui"][lang]["translation_notice"]}</p></div>' if lang == 'es' else ''
    body = f'<main id="main" class="wrap doc-layout">{sidebar(lang, "reference")}<article class="doc-content"><div class="meta-new">API / CALLBACKS</div>{translation}<div lang="en"><h1>Gameplay callbacks</h1><p class="lead">Common Lua hooks and their arguments, organized by lifecycle.</p><div class="notice"><p>Availability and arguments vary by script context. HScript note hooks may receive different arguments.</p></div><p><a href="{url(lang, "reference/")}">← API index</a> · <a href="{source}">Engine Lua template ↗</a></p>{"".join(sections)}</div></article></main>'
    return shell(lang, 'Gameplay callbacks', body, url('es' if lang == 'en' else 'en', 'reference/callbacks/'))

def hscript_types_page(lang):
    grouped = {}
    for entry in hscript_imports['entries']:
        grouped.setdefault(entry['name'], []).append(entry)
    commit = hscript_imports['commit']
    source = f'https://github.com/LeninAsto/FNF-PlusEngine/blob/{commit}/{hscript_imports["file"]}'
    cards = []
    for name, entries in sorted(grouped.items()):
        details = []
        for entry in entries:
            condition = ' and '.join(entry['conditions']) or 'No conditional in the import list'
            details.append(f'<li><a href="{source}#L{entry["line"]}">Line {entry["line"]}</a> · {escape(condition)}</li>')
        cards.append(f'<section class="api-card" id="{escape(name, quote=True)}"><h2><code>{escape(name)}</code></h2><p>Declared hxscript global type import.</p><ul>{"".join(details)}</ul></section>')
    translation = f'<div class="notice"><p>{content["ui"][lang]["translation_notice"]}</p></div>' if lang == 'es' else ''
    body = f'''<main id="main" class="wrap doc-layout">{sidebar(lang, "reference")}<article class="doc-content"><div class="meta-new">API / HSCRIPT TYPES</div>{translation}<div lang="en"><h1>hxscript global type imports</h1><p class="lead">Types declared by ScriptGlobals for the hxscript host.</p><div class="notice"><p>The engine checks whether each type resolves before registering it and may skip blocked classes. Compile-time conditions, security rules and host initialization affect availability. This list is not a guarantee for Iris or every build, nor does it document each type's members.</p></div><p>Paths identify types, not callable global functions. Duplicate declarations are grouped; each entry links to the relevant source line. The <a href="{source}#L205">registration logic</a> sets resolved paths as normal global imports.</p><p><a href="{url(lang, "reference/")}">← API index</a> · <a href="{url(lang, "guide/hscript-and-global/")}">HScript guide</a></p>{"".join(cards)}</div></article></main>'''
    return shell(lang, 'hxscript global type imports', body, url('es' if lang == 'en' else 'en', 'reference/hscript-types/'))

def global_callback_page(lang):
    sections = []
    commit = global_callbacks['commit']
    for group in global_callbacks['groups']:
        sections.append(f'<h2>{escape(group["title"])}</h2>')
        for item in group['items']:
            sections.append(api_card({'name': item['name'], 'signature': item['name'] + '(' + item['args'] + ')', 'description': item['description']}, lang, 'Global HScript callback:'))
            source = f'https://github.com/LeninAsto/FNF-PlusEngine/blob/{commit}/{item["file"]}#L{item["line"]}'
            sections.append(f'<p><a href="{source}">View dispatch in source ↗</a></p>')
    translation = f'<div class="notice"><p>{content["ui"][lang]["translation_notice"]}</p></div>' if lang == 'es' else ''
    body = f'''<main id="main" class="wrap doc-layout">{sidebar(lang, "reference")}<article class="doc-content"><div class="meta-new">API / GLOBAL HSCRIPT</div>{translation}<div lang="en"><h1>Global HScript callbacks</h1><p class="lead">Hooks for active global scripts of a launched mod.</p><div class="notice"><p>These callbacks use the global script manager and MusicBeatState or MusicBeatSubstate. Their arguments and lifetime differ from similarly named gameplay hooks. Availability depends on the build and active mod.</p></div><p><a href="{url(lang, "guide/hscript-and-global/")}">Global script guide</a> · <a href="{url(lang, "reference/callbacks/")}">Gameplay callbacks</a></p>{"".join(sections)}</div></article></main>'''
    return shell(lang, 'Global HScript callbacks', body, url('es' if lang == 'en' else 'en', 'reference/global-callbacks/'))

def special_page(lang, kind):
    data = reference_data['special'][kind]
    if kind == 'variables':
        title = 'Variables de Lua' if lang == 'es' else 'Lua variables'
        sections = []
        for section in data.get('sections', []):
            sections.append(f'<h2>{escape(translated(section.get("title"), lang))}</h2>')
            for item in section.get('items', []):
                if item['name'] in lua_variables['overrides']:
                    item = {**item, 'description': lua_variables['overrides'][item['name']]}
                sections.append(api_card(item, lang))
        sections.append('<h2>Plus Engine variables</h2>')
        sections.extend(api_card(item, lang) for item in lua_variables['additional'])
    else:
        title = 'Ejemplos externos' if lang == 'es' else 'External examples'
        sections = []
        for group in data.get('groups', []):
            links = ''.join(f'<li><a href="{escape(link["href"], quote=True)}">{escape(translated(link.get("label"), lang))} ↗</a></li>' for link in group.get('links', []) if link.get('href', '').startswith('https://'))
            sections.append(f'<h2>{escape(translated(group.get("title"), lang))}</h2><ul>{links}</ul>')
    body = f'<main id="main" class="wrap doc-layout">{sidebar(lang, "reference")}<article class="doc-content"><div class="meta-new">API / PSYCH</div><h1>{title}</h1><p><a href="{url(lang, "reference/")}">← API index</a> · <a href="/licenses/psychengine.lua-GPL-3.0.txt">Psych reference license</a></p>{"".join(sections)}</article></main>'
    return shell(lang, title, body, url('es' if lang == 'en' else 'en', f'reference/{kind}/'))

for language in ('en', 'es'):
    base = root / ('es' if language == 'es' else '')
    write(base / 'index.html', home(language))
    write(base / 'community/index.html', community(language))
    for slug, data in content['guides'].items():
        write(base / 'guide' / slug / 'index.html', guide(language, slug, data))
    write(base / 'reference/index.html', reference(language))
    write(base / 'reference/callbacks/index.html', callback_page(language))
    write(base / 'reference/global-callbacks/index.html', global_callback_page(language))
    write(base / 'reference/hscript-types/index.html', hscript_types_page(language))
    for kind in ('variables', 'snippets'):
        write(base / 'reference' / kind / 'index.html', special_page(language, kind))
    for category in reference_data['psych']:
        write(base / 'reference/psych' / category['id'] / 'index.html', api_page(language, 'psych', category['id'], category))
    for slug, page in reference_data['plus']['pages'].items():
        write(base / 'reference/plus' / slug / 'index.html', api_page(language, 'plus', slug, page))
    for path, items in sources().items():
        write(base / 'reference/source' / source_slug(path) / 'index.html', source_page(language, path, items))
if outdated:
    raise SystemExit('Outdated generated pages: ' + ', '.join(outdated))
print('Verified generated portal pages.' if check_only else 'Generated bilingual portal and English-first guides.')
