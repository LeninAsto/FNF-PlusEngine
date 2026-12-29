import { readFileSync, writeFileSync } from 'node:fs';
import { runInNewContext } from 'node:vm';

// Import the archived reference data at build time without loading its UI on
// the new site. The archive remains the source of those existing entries.
const context = { window: {}, document: { getElementById: () => null } };
runInNewContext(readFileSync('docs/old/assets/psych.js', 'utf8'), context);
const plus = JSON.parse(readFileSync('docs/old/data/plus-api.json', 'utf8').replace(/^\uFEFF/, ''));
const special = JSON.parse(readFileSync('docs/old/data/special-pages.json', 'utf8').replace(/^\uFEFF/, ''));
const categories = context.window.psychCategories || [];
const callbacks = JSON.parse(readFileSync('docs/data/callbacks.json', 'utf8'));
const globalCallbacks = JSON.parse(readFileSync('docs/data/global-callbacks.json', 'utf8'));
const guides = JSON.parse(readFileSync('docs/data/engine-guides.json', 'utf8'));
const hscriptImports = JSON.parse(readFileSync('docs/data/hscript-imports.json', 'utf8'));
const modifiers = JSON.parse(readFileSync('docs/data/modifiers-index.json', 'utf8'));
const modifierNotes = JSON.parse(readFileSync('docs/data/modifier-notes.json', 'utf8'));
const luaVariables = JSON.parse(readFileSync('docs/data/lua-variables.json', 'utf8'));
writeFileSync('docs/data/reference-content.json', JSON.stringify({psych: categories, plus, special}, null, 2) + '\n');
const entries = [];
for (const item of luaVariables.additional) entries.push({name: item.name, detail: 'Plus · Lua variable', route: 'reference/variables/'});
for (const item of modifiers.classes) {
  entries.push({name: item.name, detail: 'Modifier · parent class', route: 'reference/plus/modifiers/'});
  for (const key of item.keys) {
    entries.push({name: key.name, detail: `Modifier value · ${item.name}`, route: 'reference/plus/modifiers/', anchor: `${item.name}-${key.name}`});
  }
  for (const key of modifierNotes.classes[item.name]?.expandedKeys || []) {
    entries.push({name: key.name, detail: `Generated modifier value · ${item.name}`, route: 'reference/plus/modifiers/', anchor: `${item.name}-${key.name}`});
  }
}
for (const group of globalCallbacks.groups) {
  for (const item of group.items) {
    entries.push({name: item.name, detail: `Global HScript callback · ${item.name}(${item.args})`, route: 'reference/global-callbacks/'});
  }
}
for (const name of ['requireComponent', 'requireModifier']) {
  entries.push({name, detail: 'Lua · mod extension loader', route: 'guide/lua-modules/'});
}
for (const name of ['ActorFrame.load', 'ActorFrame.get', 'ActorFrame.destroy', 'ActorFrame.destroyAll', 'ActorFrame.playCommand', 'ActorFrame.runCommands', 'ActorFrame.loadXML', 'LoadActor', 'LoadFont', 'Def.ProxyWall']) {
  entries.push({name, detail: 'ActorFrame · Lua prelude', route: 'guide/actorframe/'});
}
for (const name of new Set(hscriptImports.entries.map(item => item.name))) {
  entries.push({name, detail: 'hxscript · declared global type import', route: 'reference/hscript-types/'});
}
for (const match of guides.actorframe.body.join('').matchAll(/<li id="([A-Za-z_]\w*)"><a href="[^"]+"><code>\1\(/g)) {
  entries.push({name: match[1], detail: `ActorFrame · actor:${match[1]}`, route: 'guide/actorframe/'});
}
for (const group of callbacks.groups) {
  for (const item of group.items) {
    entries.push({name: item.name, detail: `Callback · ${item.name}(${item.args})`, route: 'reference/callbacks/'});
  }
}
for (const section of special.variables?.sections || []) {
  for (const item of section.items || []) {
    if (item.name) entries.push({name: item.name, detail: 'Psych · Lua variable', route: 'reference/variables/'});
  }
}
for (const category of categories) {
  for (const fn of category.functions || []) {
    entries.push({name: fn.name, detail: `Psych · ${fn.signature || category.title}`, route: `reference/psych/${category.id}/`});
  }
}
for (const [id, page] of Object.entries(plus.pages || {})) {
  if (id === 'modifiers' || id === 'variables') continue;
  const values = [...(page.functions || []), ...(page.variables || []), ...(page.items || []),
    ...(page.groups || []).flatMap(group => [...(group.items || []), ...(group.functions || [])])];
  for (const value of values) {
    const name = typeof value === 'string' ? value : value.name || value.title?.en;
    if (name) entries.push({name, detail: `Plus · ${value.signature || id}`, route: `reference/plus/${id}/`});
  }
}
writeFileSync('docs/data/reference-index.json', JSON.stringify(entries, null, 2) + '\n');
console.log(`Indexed ${entries.length} reference entries.`);
