# Plus Engine Documentation Site
This repository contains the Plus Engine documentation portal, with guides, API references and an archived version of the previous website.

## Portal development

The site is published from `docs/` through Cloudflare Pages. Keep `docs/CNAME`,
`docs/_headers`, `docs/_redirects`, and the root `functions/` directory when
deploying. Former Psych and Plus documentation routes redirect to the current
reference. The community catalog and its images are stored in `docs/data/` and
`docs/assets/porters/`.

The portal's English content and interface translations live in
`docs/data/portal.json` and `docs/data/engine-guides.json`. Run
`python scripts/build-portal.py` after editing them;
commit both the source data and generated HTML. A guide can add `title_es` and
`body_es` to provide a Spanish translation. Until then its Spanish route displays
the English content with an explicit translation notice and `lang="en"`.

The portal has its own CSS and JavaScript. Its reference content is maintained
in `docs/data/reference-content.json`; run `node scripts/build-reference-index.mjs`
to regenerate the search index after editing the reference data.
Curated callback descriptions live in `docs/data/callbacks.json` and manually
reviewed source notes live in `docs/data/reviewed-api.json`. Both record their
source commit; generation fails if the inventory targets a different commit.
Run `python scripts/build-portal.py --check` to detect stale generated
HTML without changing files.

Known discrepancies in imported Psych signatures are recorded in
`docs/data/psych-compatibility.json`. The portal presents the reviewed source
declaration and warning first, with the older reference collapsed for context.

Run `python scripts/check-callback-coverage.py` to compare documented callbacks
against the local `origin/main` TemplateScript.lua and literal engine dispatches
at the pinned commit. Fetch the reference branch before checking for upstream
changes. This check does not establish runtime availability or dynamic coverage.

`python scripts/inventory-engine-api.py origin/dev` updates the searchable
source inventory from the local Git ref. The generated file records the exact
commit, source lines and textual preprocessor guards. It indexes literal
registrations, not runtime availability: the guards are not evaluated, and
dynamic registrations, types and compatibility require separate review.

After changing the inventory's source commit, run
`python scripts/inventory-hscript-imports.py` to extract the declared hxscript
global type imports for that same commit. Review the hand-written guides,
callback descriptions and source notes before updating their pinned commits.
Run `python scripts/inventory-modifiers.py` to refresh the source-derived
modifier classes and literal value keys; update the curated modifier notes
after reviewing any changes.

Use Node 24 as specified by `package.json`:

```sh
npm ci
npm run dev
npm run validate
npm run test:e2e
```

The first Playwright run may require `npx playwright install chromium`.
The existing Psych reference and its license are retained under `licenses/`.

## Formatting website files

After `npm ci`, run `python scripts/format-web.py` to format HTML, CSS and
JavaScript under `docs/`, `scripts/` and `functions/` with the locally pinned
Prettier. Pass paths to limit the scope, for example
`python scripts/format-web.py docs/assets/portal.css`. Use `--check` to report
formatting differences without writing files.

The formatter excludes `docs/old/` and skips generated portal HTML by default.
To explicitly format generated pages, pass `--include-generated`; the next
`python scripts/build-portal.py` run will overwrite that formatting, and
`python scripts/build-portal.py --check` will report it as stale until then.
Edit the generator or guide data for persistent changes instead.
