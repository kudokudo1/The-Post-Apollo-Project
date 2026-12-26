#!/usr/bin/env python3
"""Offline, explicit transition of PX-5 records to one durable card volume.

No media bytes, other widget data, or copies. Renames are same-filesystem;
a durable journal allows an interrupted transition to resume without guessing.
The caller must stop all owners of the directory before applying migration.
"""
import argparse
import json
import os
import re
import stat
import uuid
from pathlib import Path

FILES = ('hi-fi-radio-favorites.json', 'hi-fi-library-favorites.json',
         'hi-fi-docked-layout-v1.json', 'hi-fi-deck-size.json')
MANIFEST = 'px5-card-volume-v1.json'
JOURNAL = 'px5-card-migration-v1.json'
CARD_DIR = 'save-card-volumes'


def sync_dir(path):
    fd = os.open(path, os.O_RDONLY | os.O_DIRECTORY)
    try:
        os.fsync(fd)
    finally:
        os.close(fd)


def atomic_json(path, data):
    tmp = path.with_name(path.name + '.new')
    fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o600)
    try:
        with os.fdopen(fd, 'w') as stream:
            json.dump(data, stream, sort_keys=True)
            stream.write('\n')
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(tmp, path)
        sync_dir(path.parent)
    finally:
        if tmp.exists():
            tmp.unlink()


def exists(path):
    return os.path.lexists(path)


def regular(path):
    if not stat.S_ISREG(path.lstat().st_mode) or path.lstat().st_nlink != 1:
        raise ValueError(f'Not an exclusive regular file: {path.name}')


def directory(path):
    if not stat.S_ISDIR(path.lstat().st_mode):
        raise ValueError(f'Not a real directory: {path.name}')


def metadata(path):
    regular(path)
    if path.stat().st_size > 65536:
        raise ValueError('Oversized migration metadata')
    data = json.loads(path.read_text())
    if data.get('version') != 1 or not re.fullmatch(r'[0-9a-f]{32}', str(data.get('id', ''))):
        raise ValueError('Invalid volume identity')
    return data


def migrate(root, *, confirmed=False):
    if not confirmed:
        raise ValueError('Offline migration requires explicit confirmation')
    root = Path(root).absolute()
    directory(root)
    manifest, journal, volumes = root / MANIFEST, root / JOURNAL, root / CARD_DIR
    if exists(manifest):
        record = metadata(manifest)
        directory(volumes)
        directory(volumes / record['id'])
        if any(exists(root / name) for name in FILES):
            raise ValueError('Legacy and card storage both exist; refusing dual authority')
        if exists(journal):
            if metadata(journal)['id'] != record['id']:
                raise ValueError('Conflicting migration journal')
            journal.unlink(); sync_dir(root)
        return record['id']
    if exists(journal):
        record = metadata(journal)
        original = record.get('files')
        if not isinstance(original, list) or len(set(original)) != len(original) or not set(original) <= set(FILES):
            raise ValueError('Invalid migration file inventory')
    else:
        original = [name for name in FILES if exists(root / name)]
        for name in original:
            regular(root / name)
        record = {'version': 1, 'id': uuid.uuid4().hex, 'files': original}
        atomic_json(journal, record)
    if not exists(volumes):
        volumes.mkdir(mode=0o700); sync_dir(root)
    directory(volumes)
    card = volumes / record['id']
    if not exists(card):
        card.mkdir(mode=0o700); sync_dir(volumes)
    directory(card)
    if root.stat().st_dev != card.stat().st_dev:
        raise ValueError('Card volume must use the same filesystem for atomic moves')
    for name in FILES:
        source, target = root / name, card / name
        src, dst = exists(source), exists(target)
        if src: regular(source)
        if dst: regular(target)
        if name in original:
            if src == dst:
                raise ValueError(f'Ambiguous migration state: {name}')
        elif src or dst:
            raise ValueError(f'Unexpected new record: {name}')
    for name in original:
        source, target = root / name, card / name
        if exists(source):
            os.rename(source, target)
            sync_dir(root); sync_dir(card)
    atomic_json(manifest, {'version': 1, 'id': record['id']})
    journal.unlink(); sync_dir(root)
    return record['id']


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--data-dir', required=True)
    parser.add_argument('--offline-confirmed', action='store_true')
    args = parser.parse_args()
    print(migrate(args.data_dir, confirmed=args.offline_confirmed))
