#!/usr/bin/env python3
"""One-shot metadata-only station directory before a radio player exists."""
import argparse
import json
import sys
from headless_mpd import MediaBackendError
from hifi_internet_lease import current
from radio_browser_catalog import RadioBrowserCatalogSource


def search(query, cursor=None, *, permission=current, fetch=None):
    grant = permission()
    if grant is None:
        raise MediaBackendError("HIFI_INTERNET_OFF", "Raise the docked Hi-Fi antenna")
    # Fixed grant throughout the directory request; no stream relay or MPD.
    source = RadioBrowserCatalogSource(fetch=fetch, permission=lambda: grant if permission() == grant else None)
    result = source.search(query, cursor)
    if permission() != grant:
        raise MediaBackendError("HIFI_INTERNET_OFF", "Hi-Fi internet was withdrawn")
    return result


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--query', required=True)
    parser.add_argument('--cursor')
    args = parser.parse_args()
    try:
        print(json.dumps({'ok': True, 'browse': search(args.query, args.cursor)}))
    except MediaBackendError as exc:
        print(json.dumps({'ok': False, 'error': exc.reason, 'code': exc.code}))
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
