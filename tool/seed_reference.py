#!/usr/bin/env python3
# /// script
# dependencies = ["PyYAML==6.0.4"]
# ///
"""Snapshot official SEED specs from a local Git repository using PyYAML.

uv run tool/seed_reference.py doc/react_package_3.3.0 [--check]
The upstream worktree may be checked out at any revision. Pass --check to compare
the fixture with the pinned Git objects without writing files.
SEED source: Apache-2.0, see THIRD_PARTY_NOTICES.md.
"""
import argparse
import json
from pathlib import Path, PurePosixPath
import subprocess

import yaml

TAG = '@seed-design/css@3.7.1'
REVISION = '0480e4c1ccfa7d2455b5800735b1d0c9c02a8217'
# Remove each override once the pinned CSS release includes its changes.
COMPONENT_REVISIONS = {
    'floating-action-button': '44db1e4c005ddaa4b49f7c2c836c823a31b443e0',
}
ROOTAGE = PurePosixPath('packages/rootage')
FIXTURE = Path(__file__).resolve().parents[1] / 'test/fixtures/seed_official_reference.json'


def git(upstream, *args):
    return subprocess.check_output(['git', '-C', str(upstream), *args], encoding='utf-8')


def snapshot(upstream):
    revision = git(upstream, 'rev-parse', '--verify', f'refs/tags/{TAG}^{{commit}}').strip()
    if revision != REVISION:
        raise SystemExit(f'{TAG} resolves to {revision}; expected {REVISION}')

    def data_at(path, source=revision):
        return (yaml.safe_load(git(upstream, 'show', f'{source}:{path}')) or {}).get('data')

    yaml_paths = git(upstream, 'ls-tree', '-rz', '--name-only', revision, '--', str(ROOTAGE))
    paths = sorted(
        PurePosixPath(path)
        for path in yaml_paths.split('\0')
        if path.endswith('.yaml')
    )
    tokens = {}
    components = {}
    sources = []
    for path in paths:
        if path.parent == ROOTAGE:
            data = data_at(path)
            if isinstance(data, dict):
                tokens.update((name, token['values']) for name, token in data.get('tokens', {}).items())
                sources.append(str(path))
    for path in paths:
        if path.parent == ROOTAGE / 'components':
            data = data_at(path, COMPONENT_REVISIONS.get(path.stem, revision))
            if data is not None:
                components[path.stem] = data.get('definitions', {})
                sources.append(str(path))
    return {
        'upstream': 'https://github.com/daangn/seed-design',
        'tag': TAG,
        'revision': revision,
        'componentRevisions': COMPONENT_REVISIONS,
        'sources': sources,
        'tokens': tokens,
        'components': components,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('upstream', type=Path)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()

    reference = snapshot(args.upstream)
    if args.check:
        pinned = json.loads(FIXTURE.read_text(encoding='utf-8'))
        differences = sorted(
            key for key in pinned.keys() | reference.keys()
            if pinned.get(key) != reference.get(key)
        )
        if differences:
            raise SystemExit('Official SEED reference differs from fixture: ' + ', '.join(differences))
    else:
        FIXTURE.write_text(json.dumps(reference, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(f'{TAG} at {REVISION}: {len(reference["tokens"])} tokens, '
          f'{len(reference["components"])} component specifications')


if __name__ == '__main__':
    main()
