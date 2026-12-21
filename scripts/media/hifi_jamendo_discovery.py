"""Jamendo Discovery read-only catalog and per-track artist-approved download.

No playback/client login/prefetch. The only download authority is a fresh
exact-ID Tracks result from Jamendo, not QML text or a search snapshot.
"""
from __future__ import annotations

import json
import os
import re
import sys
import tempfile
import time
from pathlib import Path
from hifi_internet_lease import current as internet_grant, interrupt_on_revoke
from urllib.parse import urlencode, urlsplit
from urllib.request import HTTPRedirectHandler, Request, build_opener

API = "https://api.jamendo.com/v3.0/tracks/"
BROWSE = "https://www.jamendo.com/"
MATCH_ID = re.compile(r"[1-9][0-9]{0,11}\Z")
MATCH_CLIENT = re.compile(r"[A-Za-z0-9_-]{4,100}\Z")
STORAGE = re.compile(r"prod-[0-9]{1,3}\.storage\.jamendo\.com\Z")
MAX_AUDIO = 64 * 1024 * 1024
MAX_JSON = 500_000


class Refuse(Exception):
    pass


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        # Fail closed: no transfer of app credentials or provider download URLs
        # to a redirect destination. The official page remains available.
        return None


def download_url(value, track):
    try:
        if not isinstance(value, str) or len(value) > 240 or not value.isascii():
            return None
        p = urlsplit(value)
        if (p.scheme != "https" or not STORAGE.fullmatch(p.netloc)
                or p.path != f"/download/track/{track}/mp32/" or p.query or p.fragment
                or p.geturl() != value):
            return None
        return value
    except ValueError:
        return None


def display(value, fallback):
    return "".join(c for c in str(value or fallback)[:140] if c.isprintable()) or fallback


def mp3_prefix(data):
    return len(data) >= 4 and (data.startswith(b"ID3")
            or (data[0] == 255 and data[1] & 224 == 224 and data[1] & 6 == 2))


class Discovery:
    def __init__(self, client=None, fetch=None, downloads=None, *, permission=None):
        self.client = os.environ.get("POST_APOLLO_JAMENDO_CLIENT_ID", "") if client is None else client
        self.fetch = fetch if fetch is not None else build_opener(NoRedirect()).open
        self.downloads = downloads if downloads is not None else Path.home() / "Downloads"
        self.permission = permission
        self.grant = permission() if permission is not None else None

    def require_internet(self):
        if self.permission is not None and (self.grant is None or self.permission()!=self.grant):
            raise Refuse("Hi-Fi internet is off. Raise the docked antenna.")

    def api(self, **params):
        self.require_internet()
        if not MATCH_CLIENT.fullmatch(self.client):
            raise Refuse("Configure your own Jamendo app client ID to search, or open Jamendo in your browser.")
        req = Request(API + "?" + urlencode(dict(client_id=self.client, format="json",
                      audiodlformat="mp32", type="single albumtrack", **params)),
                      headers={"Accept": "application/json"})
        try:
            with self.fetch(req, timeout=8) as response, interrupt_on_revoke(response,self.permission,self.grant):
                self.require_internet()
                content = response.read(MAX_JSON + 1)
            self.require_internet()
            if len(content) > MAX_JSON:
                raise Refuse("Jamendo returned too much data.")
            doc = json.loads(content)
            if not isinstance(doc, dict) or doc.get("headers", {}).get("status") != "success":
                raise Refuse("Jamendo rejected the request. Check app registration or try later.")
            rows = doc.get("results")
            if not isinstance(rows, list):
                raise Refuse("Jamendo returned an incomplete response.")
            return [r for r in rows[:20] if isinstance(r, dict)]
        except Refuse:
            raise
        except (OSError, ValueError, AttributeError):
            raise Refuse("Jamendo is unreachable or returned an invalid response.") from None

    def search(self, query):
        query = query.strip()
        if not 1 <= len(query) <= 120 or any(not ch.isprintable() for ch in query):
            raise Refuse("Enter one artist, title or genre (up to 120 characters).")
        out, seen = [], set()
        for row in self.api(search=query, order="relevance", limit=20):
            track = row.get("id")
            if not isinstance(track, str) or not MATCH_ID.fullmatch(track) or track in seen:
                continue
            seen.add(track)
            out.append(dict(id=track, title=display(row.get("name"), "Untitled track"),
                            artist=display(row.get("artist_name"), "Unknown artist"),
                            provider="Jamendo", page=BROWSE + "track/" + track,
                            download=row.get("audiodownload_allowed") is True
                            and download_url(row.get("audiodownload"), track) is not None))
        return {"items": out}

    def save(self, track):
        if not isinstance(track, str) or not MATCH_ID.fullmatch(track):
            raise Refuse("Choose a track from Discovery.")
        rows = self.api(id=track, limit=1)
        row = next((r for r in rows if r.get("id") == track), {})
        url = download_url(row.get("audiodownload"), track) if row.get("audiodownload_allowed") is True else None
        if not url:
            raise Refuse("Direct download is unavailable. Check the official track page.")
        # Direct save is explicit; no mirrored cache, persistence of search
        # results, player ownership, or automatic Library indexing/import.
        target = self.downloads / ("Jamendo-" + track + ".mp3")
        temporary = None
        try:
            if not self.downloads.is_dir():
                raise Refuse("Your Downloads folder is unavailable. Use the official track page.")
            if target.exists() or target.is_symlink():
                raise Refuse("This download already exists in Downloads; nothing was replaced.")
            req = Request(url, headers={"Accept": "audio/mpeg"})
            deadline = time.monotonic() + 40
            self.require_internet()
            with self.fetch(req, timeout=8) as response, interrupt_on_revoke(response,self.permission,self.grant):
                self.require_internet()
                if response.headers.get_content_type() not in ("audio/mpeg", "audio/mp3", "application/octet-stream"):
                    raise Refuse("Jamendo did not return MP3 audio. Try its official track page.")
                declared = response.headers.get("Content-Length")
                if declared is not None and not 32 <= int(declared) <= MAX_AUDIO:
                    raise Refuse("This file is outside the supported download size.")
                with tempfile.NamedTemporaryFile(dir=self.downloads, prefix=".post-apollo-jamendo-", delete=False) as handle:
                    temporary = Path(handle.name)
                    piece = response.read(32)
                    if not mp3_prefix(piece):
                        raise Refuse("Jamendo did not return an MP3 file.")
                    size = 0
                    while piece:
                        self.require_internet()
                        size += len(piece)
                        if size > MAX_AUDIO or time.monotonic() > deadline:
                            raise Refuse("Download exceeded the background limit.")
                        handle.write(piece)
                        piece = response.read(64 * 1024)
                if size < 32 or (declared is not None and size != int(declared)):
                    raise Refuse("Jamendo returned an incomplete MP3.")
            # A same-directory hard link publishes only a complete file and
            # refuses collisions, including symlink destinations.
            self.require_internet()
            os.link(temporary, target)
            return {"file": target.name}
        except Refuse:
            raise
        except (OSError, ValueError):
            raise Refuse("Could not save the direct download. Try the official track page.") from None
        finally:
            if temporary is not None:
                temporary.unlink(missing_ok=True)


def main(args):
    try:
        source = Discovery(permission=internet_grant)
        if len(args) == 2 and args[0] == "search":
            result = source.search(args[1])
        elif len(args) == 2 and args[0] == "save":
            result = source.save(args[1])
        else:
            raise Refuse("Unsupported Discovery request.")
        print(json.dumps(dict(ok=True, **result), ensure_ascii=True))
    except Refuse as exc:
        print(json.dumps({"ok": False, "error": str(exc)}, ensure_ascii=True))


if __name__ == "__main__":
    main(sys.argv[1:])
