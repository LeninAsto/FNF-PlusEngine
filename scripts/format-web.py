#!/usr/bin/env python3
"""Format website HTML, CSS and JavaScript with the project's Prettier."""

import argparse
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DOCS = ROOT / 'docs'
ARCHIVE = DOCS / 'old'
PRETTIER = ROOT / 'node_modules' / 'prettier' / 'bin' / 'prettier.cjs'
EXTENSIONS = {'.html', '.css', '.js', '.mjs', '.cjs'}
IGNORED = {'node_modules', '.git', 'test-results', 'playwright-report', 'dist'}


def generated_html(path):
    if path.suffix.lower() != '.html' or not path.is_relative_to(DOCS):
        return False
    parts = path.relative_to(DOCS).parts
    if parts and parts[0] == 'es':
        parts = parts[1:]
    return parts == ('index.html',) or (parts and parts[0] in {'guide', 'reference', 'community'})


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('paths', nargs='*', help='Files or directories relative to the repository (default: docs, scripts, functions)')
    parser.add_argument('--check', action='store_true', help='Report formatting differences without changing files')
    parser.add_argument('--include-generated', action='store_true', help='Also format generated portal HTML; regenerating the portal will overwrite these changes')
    args = parser.parse_args()

    node = shutil.which('node')
    if not node or not PRETTIER.is_file():
        parser.error('Node.js and the local Prettier package are required. Run npm ci first.')

    files = set()
    skipped_generated = 0
    for raw in args.paths or ['docs', 'scripts', 'functions']:
        path = (ROOT / raw).resolve()
        if not path.is_relative_to(ROOT):
            parser.error(f'Path is outside the repository: {raw}')
        if not path.exists():
            parser.error(f'Path does not exist: {raw}')
        candidates = [path] if path.is_file() else path.rglob('*')
        for candidate in candidates:
            if not candidate.is_file() or candidate.suffix.lower() not in EXTENSIONS:
                continue
            resolved = candidate.resolve()
            if not resolved.is_relative_to(ROOT) or resolved.is_relative_to(ARCHIVE):
                continue
            if any(part in IGNORED for part in resolved.relative_to(ROOT).parts):
                continue
            if generated_html(resolved) and not args.include_generated:
                skipped_generated += 1
                continue
            files.add(resolved)

    if skipped_generated:
        print(f'Skipped {skipped_generated} generated HTML files; use --include-generated to format them.', flush=True)
    if not files:
        print('No eligible files found.')
        return 0

    ordered = sorted(files)
    result = 0
    for offset in range(0, len(ordered), 30):
        batch = [str(path.relative_to(ROOT)) for path in ordered[offset:offset + 30]]
        process = subprocess.run([node, str(PRETTIER), '--check' if args.check else '--write', *batch], cwd=ROOT)
        result = max(result, process.returncode)
    return result


if __name__ == '__main__':
    sys.exit(main())
