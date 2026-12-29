import { existsSync, readFileSync, readdirSync, statSync } from "node:fs";
import { extname, join, relative, resolve } from "node:path";

const root = resolve("docs");
const errors = [];
const required = [
  "index.html",
  "es/index.html",
  "assets/portal.css",
  "assets/portal.js",
  "assets/portal-search.js",
  "data/portal.json",
  "data/engine-guides.json",
  "data/reviewed-api.json",
  "data/callbacks.json",
  "data/reference-content.json",
  "data/reference-index.json",
  "data/engine-api-index.json",
  "data/hscript-imports.json",
  "data/ports.json",
  "licenses/psychengine.lua-GPL-3.0.txt",
  "assets/pluslogo.png",
];
required.push("data/psych-compatibility.json", "data/guide-search-index.json");
required.push("data/global-callbacks.json");
required.push("data/modifiers-index.json", "data/modifier-notes.json");
required.push(
  "data/parameter-notes.json",
  "data/lua-variables.json",
  "assets/portal-community.js",
  "community/index.html",
  "es/community/index.html",
);
for (const item of required) {
  const file = join(root, item);
  if (!existsSync(file) || statSync(file).size === 0)
    errors.push(`Missing or empty: docs/${item}`);
}

function walk(dir) {
  return readdirSync(dir, { withFileTypes: true }).flatMap((entry) => {
    if (dir === root && entry.name === "old") return [];
    return entry.isDirectory()
      ? walk(join(dir, entry.name))
      : [join(dir, entry.name)];
  });
}

const files = walk(root);
const ports = JSON.parse(readFileSync(join(root, "data/ports.json"), "utf8"));
for (const porter of ports.porters || []) {
  if (!porter.avatar || !existsSync(join(root, porter.avatar)))
    errors.push(`Missing community avatar: ${porter.avatar}`);
}
for (const file of files.filter((item) => extname(item) === ".json")) {
  try {
    JSON.parse(readFileSync(file, "utf8").replace(/^\uFEFF/, ""));
  } catch (error) {
    errors.push(`Invalid JSON: ${relative(root, file)} (${error.message})`);
  }
}
for (const file of files.filter((item) => extname(item) === ".html")) {
  const html = readFileSync(file, "utf8");
  if (!html.includes("assets/site.css") && !html.includes("assets/portal.css"))
    errors.push(`Missing shared CSS: ${relative(root, file)}`);
  if (/Astro|Starlight/.test(html))
    errors.push(`Framework reference remains: ${relative(root, file)}`);
  for (const match of html.matchAll(/(?:src|href)="([^"#?]+)"/g)) {
    const target = match[1];
    if (/^(?:https?:|mailto:|tel:|#)/.test(target)) continue;
    let diskPath = target.startsWith("/")
      ? resolve(root, "." + target)
      : resolve(join(file, "..", target));
    if (target.endsWith("/")) diskPath = join(diskPath, "index.html");
    if (diskPath.startsWith(root) && !existsSync(diskPath))
      errors.push(`Broken local asset in ${relative(root, file)}: ${target}`);
  }
}
// Search links must reach an actual anchor in both localized generated pages.
const pageIds = new Map();
function checkSearchTarget(route, id, language) {
  const file = join(root, language, route, "index.html");
  if (!existsSync(file)) {
    errors.push(`Missing search page: ${relative(root, file)}`);
    return;
  }
  if (!pageIds.has(file)) {
    const html = readFileSync(file, "utf8");
    pageIds.set(
      file,
      new Set([...html.matchAll(/\bid="([^"]+)"/g)].map((match) => match[1])),
    );
  }
  if (!pageIds.get(file).has(id))
    errors.push(`Missing search anchor in ${relative(root, file)}: ${id}`);
}
const searchEntries = JSON.parse(
  readFileSync(join(root, "data/reference-index.json"), "utf8"),
);
const inventory = JSON.parse(
  readFileSync(join(root, "data/engine-api-index.json"), "utf8"),
);
const guides = JSON.parse(
  readFileSync(join(root, "data/guide-search-index.json"), "utf8"),
);
for (const language of ["", "es"]) {
  for (const guide of guides) {
    if (!existsSync(join(root, language, guide.route, "index.html")))
      errors.push(`Missing guide search page: ${language}/${guide.route}`);
  }
  for (const entry of searchEntries)
    checkSearchTarget(entry.route, entry.anchor || entry.name, language);
  for (const entry of inventory.entries) {
    const slug = entry.file
      .replace(/^source\//, "")
      .replace(/\.hx$/, "")
      .replaceAll("/", "-")
      .toLowerCase();
    checkSearchTarget(
      `reference/source/${slug}/`,
      `${entry.name}-${entry.line}`,
      language,
    );
  }
}
if (errors.length) {
  console.error(errors.map((item) => `- ${item}`).join("\n"));
  process.exit(1);
}
console.log(
  `Validated ${files.length} static files in docs/ (${files.filter((file) => file.endsWith(".html")).length} pages).`,
);
