#!/usr/bin/env python3
"""
Persistent Sway geometry bridge for MessagingW.qml.

Protocol on stdin: newline-delimited JSON.

  {"op":"watch","enabled":true}
  {"op":"sample"}
  {"op":"config","appSelectorWidth":110,"contactListWidth":200,
   "discordGap":0,"discordInset":1,"minimumSharedWidth":311,
   "minimumSharedHeight":260}
  {"op":"mode","discordSelected":true,"discordReady":true,"discordDocked":true}
  {"op":"sync","target":"social|discord","x":0,"y":0,
   "width":100,"height":100,"focus":false,"setup":false}
  {"op":"centerDiscord","x":0,"y":0}
  {"op":"showDiscord","focus":true}
  {"op":"hideDiscord"}
  {"op":"focusDiscord"}

stdout: newline-delimited JSON snapshots:
  {"social":{"rect":...,"focused":...},"discord":{...}}

The helper uses direct Sway IPC sockets. It intentionally does not invoke
swaymsg or jq in the live geometry path.
"""

from __future__ import annotations

import argparse
import importlib.util
from pathlib import Path
import json
import os
import re
import socket
import secrets
import struct
import sys
import threading
import time
from collections import deque
from typing import Any

MAGIC = b"i3-ipc"
HEADER = struct.Struct("=6sII")

IPC_COMMAND = 0
IPC_GET_TREE = 4
IPC_SUBSCRIBE = 2
IPC_EVENT_WINDOW = 0x80000003
MAX_EVENT_BYTES = 4 * 1024 * 1024


class SwayIPC:
    def __init__(self) -> None:
        self.sock: socket.socket | None = None

    @staticmethod
    def socket_path() -> str:
        path = os.environ.get("SWAYSOCK") or os.environ.get("I3SOCK")
        if path:
            return path

        # One-time fallback only. The live loop never spawns swaymsg/jq.
        return subprocess.check_output(
            ["sway", "--get-socketpath"],
            text=True,
        ).strip()

    def connect(self) -> None:
        self.close()
        sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        sock.connect(self.socket_path())
        self.sock = sock

    def close(self) -> None:
        if self.sock is not None:
            try:
                self.sock.close()
            except OSError:
                pass
            self.sock = None

    def _recv_exact(self, count: int) -> bytes:
        if self.sock is None:
            raise ConnectionError("Sway IPC socket is not connected")

        chunks: list[bytes] = []
        remaining = count

        while remaining:
            chunk = self.sock.recv(remaining)
            if not chunk:
                raise ConnectionError("Sway IPC socket closed")
            chunks.append(chunk)
            remaining -= len(chunk)

        return b"".join(chunks)

    def request(self, message_type: int, payload: str = "") -> Any:
        encoded = payload.encode("utf-8")

        for attempt in range(2):
            try:
                if self.sock is None:
                    self.connect()

                assert self.sock is not None
                self.sock.sendall(
                    HEADER.pack(MAGIC, len(encoded), message_type)
                    + encoded
                )

                raw_header = self._recv_exact(HEADER.size)
                magic, length, response_type = HEADER.unpack(raw_header)

                if magic != MAGIC:
                    raise ConnectionError("Invalid Sway IPC response magic")

                raw_payload = self._recv_exact(length)

                # Sway replies with JSON for GET_TREE and RUN_COMMAND.
                return json.loads(raw_payload.decode("utf-8"))

            except (OSError, ConnectionError, json.JSONDecodeError):
                self.close()
                if attempt == 1:
                    raise
                time.sleep(0.002)

        raise RuntimeError("unreachable")

    def read_event(self) -> tuple[int, Any]:
        """Read one frame from a dedicated, already subscribed Sway socket."""
        raw_header = self._recv_exact(HEADER.size)
        magic, length, message_type = HEADER.unpack(raw_header)
        if magic != MAGIC or length > MAX_EVENT_BYTES:
            raise ConnectionError("Invalid Sway subscription event")
        payload = json.loads(self._recv_exact(length).decode("utf-8"))
        return message_type, payload


def walk_tree(node: dict[str, Any]):
    yield node

    for key in ("nodes", "floating_nodes"):
        for child in node.get(key, []) or []:
            yield from walk_tree(child)


def walk_tree_with_scratchpad_owner(
    node: dict[str, Any], in_scratch_workspace: bool = False,
    inherited_scratchpad_owner: bool = False,
):
    """Yield Sway tree nodes with exact floating-parent scratchpad context.

    Sway can serialize scratchpad ownership on a floating wrapper instead of
    its XDG child. Only a single-child `floating_con` with `fresh` in the
    synthetic `__i3_scratch` workspace may pass that state to descendants.
    A workspace path or a window title alone must never unlock a cold-start
    Electron main window.
    """
    if node.get("type") == "workspace":
        in_scratch_workspace = node.get("name") == "__i3_scratch"
        inherited_scratchpad_owner = False

    children = (node.get("nodes", []) or []) + (
        node.get("floating_nodes", []) or []
    )
    current_owner = (
        in_scratch_workspace
        and node.get("type") == "floating_con"
        and normalized_identity(node.get("scratchpad_state")) == "fresh"
        and len(children) == 1
    )
    owned = inherited_scratchpad_owner or current_owner
    yield node, owned
    for child in children:
        yield from walk_tree_with_scratchpad_owner(
            child, in_scratch_workspace, owned
        )


def exact_social_guest_wrap(tree: dict[str, Any], guest_id: int):
    """Inspect exact visible native actors and single-child scratchpad ancestry.

    The actual XDG leaf must own floating geometry for Stage Director. Sway's
    floating split wrapper can otherwise absorb floating-enable while resize
    and absolute move on the leaf fail. Never flatten a multi-window group.
    """
    if type(guest_id) is not int or guest_id <= 0:
        return None
    guests, hosts = [], []

    def visit(node, parents=()):
        if not isinstance(node, dict):
            return
        if node.get("visible") is True:
            if node.get("name") == "QS_SOCIAL_MENU":
                hosts.append((node, parents))
            if (is_vesktop_node(node) and isinstance(node.get("rect"), dict)
                    and vesktop_window_kind(node["rect"], node.get("name")) == "main"):
                guests.append((node, parents))
        for k in ("nodes", "floating_nodes"):
            for child in node.get(k, []) or []:
                visit(child, parents + (node,))

    visit(tree)
    candidates = [(g,p) for g,p in guests if g.get("id") == guest_id]
    if len(candidates) != 1:
        return None
    guest, parents = candidates[0]
    if guest.get("shell") != "xdg_shell":
        return None
    # Refuse even ordinary geometry mutations into a known wrapper if
    # the exact actor/host is ambiguous.
    nested = bool(parents and parents[-1].get("type") in ("con","floating_con"))
    if len(guests) != 1 or len(hosts) != 1:
        return ("REFUSED",) if nested else None
    host, host_parents = hosts[0]
    host_rect = compact_rect(host.get("rect"))
    if (host.get("shell") != "xdg_shell" or host.get("id") == guest_id
            or type(host.get("id")) is not int or host["id"] <= 0
            or host_rect is None):
        return ("REFUSED",) if nested else None
    work = next((p for p in reversed(parents) if p.get("type") == "workspace"), None)
    host_work = next((p for p in reversed(host_parents) if p.get("type") == "workspace"), None)
    if (not work or work is not host_work or not parents
            or type(work.get("id")) is not int):
        return ("REFUSED",) if nested else None
    host_box = tuple(host_rect[k] for k in ("x","y","width","height"))
    chain = tuple(p for p in parents[parents.index(work)+1:]
                  if p.get("type") in ("con", "floating_con"))
    if not chain:
        if guest in work.get("floating_nodes", []):
            return ("DIRECT", host.get("id"), work.get("id"), host_box)
        return None
    # A wrapped actor may not be treated as an ordinary exact floating leaf.
    # Inspect the complete path before asking split none to flatten upwards.
    # The upstream command recursively flattens single-child parents and
    # preserves scratchpad custody; only known scratchpad roots qualify.
    outer = chain[0]
    allowed = (len(chain) <= 8
               and outer.get("type") == "floating_con"
               and outer in work.get("floating_nodes", [])
               and outer.get("scratchpad_state") in ("fresh", "changed")
               and guest.get("fullscreen_mode") == 0
               and host.get("fullscreen_mode") == 0)
    for i, wrapper in enumerate(chain):
        child = chain[i+1] if i+1 < len(chain) else guest
        allowed = (allowed and wrapper.get("fullscreen_mode") == 0
                   and not wrapper.get("app_id") and not wrapper.get("shell")
                   and len(wrapper.get("nodes", [])) == 1
                   and wrapper["nodes"][0] is child
                   and not wrapper.get("floating_nodes"))
    return ("WRAPPED" if allowed else "REFUSED",host.get("id"),work.get("id"),host_box)


def compact_rect(rect: Any) -> dict[str, int] | None:
    if not isinstance(rect, dict):
        return None

    try:
        return {
            "x": int(rect.get("x", 0)),
            "y": int(rect.get("y", 0)),
            "width": int(rect.get("width", 0)),
            "height": int(rect.get("height", 0)),
        }
    except (TypeError, ValueError):
        return None


BROWSER_SITES = ("x", "instagram", "facebook", "reddit", "threads", "pinterest",
                 "truthsocial", "bluesky", "tumblr", "tiktok", "snapchat",
                 "linkedin", "mastodon", "nextdoor", "steamchat", "element",
                 "groupme", "lemon8", "quora", "pixelfed", "zalo",
                 "whatsappweb", "messengerweb", "linechrome")

# Keep exactly the same stable identity shape as XBrowser.py. Do not use the
# display name or a substring match for a Sway window's XWayland class.
BROWSER_IDENTITY_ID = re.compile(r"^identity-[1-9][0-9]{0,8}$")


def validate_browser_identity(value: Any) -> str | None:
    if value is None:
        return None
    if not isinstance(value, str) or not BROWSER_IDENTITY_ID.fullmatch(value):
        raise ValueError("Invalid Post-Apollo browser identity ID")
    return value


def browser_window_class(site: str, identity_id: str | None = None) -> str:
    if site not in BROWSER_SITES:
        raise ValueError("Unsupported Social browser site")
    identity = validate_browser_identity(identity_id)
    return f"post-apollo-{site}" + (f"-{identity}" if identity is not None else "")

VESKTOP_WAYLAND_IDS = {"vesktop", "dev.vencord.vesktop"}
VESKTOP_X11_CLASSES = {"vesktop"}

# Upstream Vesktop's splash BrowserWindow is exactly 300x350 and has no
# document title in splash.html. The real Discord window may legitimately be
# restored very small, so size alone is never enough to call something splash.
VESKTOP_SPLASH_WIDTH = 300
VESKTOP_SPLASH_HEIGHT = 350
VESKTOP_SPLASH_TOLERANCE = 80
VESKTOP_SPLASH_GENERIC_TITLES = {"", "vesktop", "electron", "loading vesktop..."}


def normalized_identity(value: Any) -> str:
    return str(value or "").strip().lower()


def is_vesktop_node(node: dict[str, Any]) -> bool:
    app_id = normalized_identity(node.get("app_id"))
    sandbox_app_id = normalized_identity(node.get("sandbox_app_id"))
    props = node.get("window_properties") or {}
    window_class = normalized_identity(props.get("class"))
    instance = normalized_identity(props.get("instance"))
    return (
        app_id in VESKTOP_WAYLAND_IDS
        or sandbox_app_id == "dev.vencord.vesktop"
        or window_class in VESKTOP_X11_CLASSES
        or instance in VESKTOP_X11_CLASSES
    )


def vesktop_window_kind(rect: dict[str, int], name: Any) -> str:
    width = int(rect["width"])
    height = int(rect["height"])
    title = normalized_identity(name)

    splash_sized = (
        abs(width - VESKTOP_SPLASH_WIDTH) <= VESKTOP_SPLASH_TOLERANCE
        and abs(height - VESKTOP_SPLASH_HEIGHT) <= VESKTOP_SPLASH_TOLERANCE
    )
    splash_named = title in VESKTOP_SPLASH_GENERIC_TITLES

    return "splash" if splash_sized and splash_named else "main"


DESKTOP_SERVICES = frozenset(("signal","viber","wechat"))
_desktop_actor_reader = None


def desktop_actor(tree, profile):
    global _desktop_actor_reader
    if not profile:
        return None
    if _desktop_actor_reader is None:
        path=Path(__file__).resolve().parents[2]/"services/messaging/DesktopWindowBridge.py"
        spec=importlib.util.spec_from_file_location("social_desktop_window_owner",path)
        if not spec or not spec.loader:
            return None
        module=importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        _desktop_actor_reader=module.observed_marked_actor
    service,cid,pid,_=profile
    return _desktop_actor_reader(tree,service,cid,pid)


def snapshot_from_tree(
    tree: dict[str, Any], browser_identity_id: str | None = None, desktop_profile=None,
) -> dict[str, Any]:
    # Pass None to preserve the exact existing legacy window discovery.
    scoped_identity = validate_browser_identity(browser_identity_id)
    social: dict[str, Any] | None = None
    discord_candidates: list[dict[str, Any]] = []
    browser_candidates: dict[str, list[dict[str, Any]]] = {site: [] for site in BROWSER_SITES}
    exact_browser_candidates = {site: [] for site in BROWSER_SITES}
    exact_hosts = []
    visible_browser_ids = set()
    visible_desktop_ids = set()
    # Passive UI-only presence reporting. Unlike the existing geometry
    # candidates, this includes exact managed Chromium classes in scratchpad
    # and never grants focus/move/resize authority.
    observed_browser_sites: set[str] = set()
    expected_browser_classes = {
        browser_window_class(site, scoped_identity): site for site in BROWSER_SITES
    }

    for node, inherited_scratchpad_owner in walk_tree_with_scratchpad_owner(tree):
        rect = compact_rect(node.get("rect"))
        if rect is None:
            continue

        visible = bool(node.get("visible", False))
        if visible and type(node.get("id")) is int and node["id"]>0 and any("post-apollo-social-desktop-"+service in (node.get("marks") or []) for service in DESKTOP_SERVICES):
            visible_desktop_ids.add(node["id"])
        entry = {
            "rect": rect,
            "focused": bool(node.get("focused", False)),
            "visible": visible,
        }

        # Vesktop may be a native Wayland client or an XWayland client, and a
        # scratchpad window is not necessarily visible. Discover it before the
        # visible-only filtering and carry its exact Sway container id.
        if is_vesktop_node(node):
            discord_entry = dict(entry)
            discord_entry["name"] = node.get("name")
            discord_entry["conId"] = int(node.get("id", 0))
            discord_entry["appId"] = node.get("app_id")
            discord_entry["sandboxAppId"] = node.get("sandbox_app_id")
            discord_entry["shell"] = node.get("shell")
            # The floating parent can own Sway's scratchpad state while the
            # XDG child reports 'none'. Only an exact single-child wrapper in
            # __i3_scratch passes that evidence after a helper restart.
            own_scratchpad_state = normalized_identity(
                node.get("scratchpad_state")
            )
            discord_entry["scratchpadState"] = (
                "fresh" if inherited_scratchpad_owner else own_scratchpad_state
            )
            discord_entry["kind"] = vesktop_window_kind(
                rect,
                discord_entry["name"],
            )
            discord_entry["windowClass"] = (
                (node.get("window_properties") or {}).get("class")
            )
            discord_candidates.append(discord_entry)

        if visible and node.get("name") == "QS_SOCIAL_MENU":
            host_entry = dict(entry, conId=node.get("id"), shell=node.get("shell"))
            exact_hosts.append(host_entry)
            if social is None:
                social = host_entry

        if visible and isinstance(node.get("id"),int) and not isinstance(node["id"],bool) and node["id"]>0 and isinstance((node.get("window_properties") or {}).get("class"),str):
            cls=(node.get("window_properties") or {})["class"]
            if any(cls==browser_window_class(site) or re.fullmatch(re.escape(browser_window_class(site))+r"-identity-[1-9][0-9]{0,8}",cls) for site in BROWSER_SITES):
                visible_browser_ids.add(node["id"])
        # Mark a provider as open only for an existing, exact-class Sway
        # container in the current browser scope. Hidden scratchpad windows
        # count as background-open; another identity's window never does.
        window_class = (node.get("window_properties") or {}).get("class")
        if isinstance(window_class, str) and type(node.get("id")) is int:
            if node["id"] > 0:
                open_site = expected_browser_classes.get(window_class)
                if open_site is not None:
                    observed_browser_sites.add(open_site)

        # Legacy browser geometry discovery stays visible-only. The UI
        # presence signal above does NOT broaden geometry/focus authority.
        if type(node.get("id")) is int and node["id"] > 0 and isinstance(window_class, str) and window_class in expected_browser_classes:
            site = expected_browser_classes[window_class]
            exact_browser_candidates[site].append(dict(entry, conId=node["id"], windowClass=window_class,
                browserIdentityId=scoped_identity, shell=node.get("shell")))
        if not visible and scoped_identity is None:
            continue
        for site in BROWSER_SITES:
            if window_class != browser_window_class(site, scoped_identity):
                continue
            if scoped_identity is None:
                browser_candidates[site].append(entry)
            else:
                con_id = node.get("id")
                if type(con_id) is not int or con_id <= 0:
                    continue
                scoped_entry = dict(entry)
                scoped_entry["conId"] = con_id
                scoped_entry["windowClass"] = window_class
                scoped_entry["browserIdentityId"] = scoped_identity
                browser_candidates[site].append(scoped_entry)

    discord: dict[str, Any] | None = None

    if discord_candidates:
        discord = max(
            discord_candidates,
            key=lambda item: (
                bool(item.get("visible", False)),
                item.get("kind") == "main",
                item["rect"]["width"] * item["rect"]["height"],
                bool(item.get("focused", False)),
            ),
        )

    browser_windows = {
        site: (
            max(browser_candidates[site],
                key=lambda item: item["rect"]["width"] * item["rect"]["height"],
                default=None)
            if scoped_identity is None else
            # More than one window with the *same* identity class is ambiguous.
            # Fail closed rather than choosing whichever happens to be bigger.
            (browser_candidates[site][0]
             if len(browser_candidates[site]) == 1 else None)
        )
        for site in BROWSER_SITES
    }

    return {
        "social": social,
        "discord": discord,
        # UI status only: exact live Sway containers, including scratchpad.
        # This list never participates in geometry command selection.
        "openBrowserSites": sorted(observed_browser_sites),
        "exactBrowser": {site: rows[0] for site, rows in exact_browser_candidates.items()
                         if len(rows) == 1 and rows[0]["visible"] and rows[0]["shell"] in ("xwayland", "xdg_shell")},
        "visibleExternalIds": sorted({row["conId"] for row in discord_candidates if row["visible"] and row["conId"]>0}
            | visible_browser_ids | visible_desktop_ids),
        "desktop": desktop_actor(tree,desktop_profile),
        "exactSocial": exact_hosts[0] if len(exact_hosts)==1 and type(exact_hosts[0]["conId"]) is int
                       and exact_hosts[0]["conId"]>0 and exact_hosts[0]["shell"]=="xdg_shell" else None,
        **browser_windows,
    }


def verified_external_vesktop_focus(event: Any, tree: Any) -> dict[str, Any] | None:
    """Focus event is a hint, not authority: require one matching live main view.

    Return only the exact container ID. Never forward titles, account data,
    or arbitrary Sway event fields to the Quickshell controller.
    """
    if not isinstance(event, dict) or event.get("change") != "focus":
        return None
    container = event.get("container")
    if not isinstance(container, dict):
        return None
    con_id = container.get("id")
    if type(con_id) is not int or con_id <= 0 or not isinstance(tree, dict):
        return None

    candidates = []
    for node in walk_tree(tree):
        rect = compact_rect(node.get("rect"))
        if (type(node.get("id")) is not int or node["id"] <= 0
                or not is_vesktop_node(node)
                or not (node.get("visible") is True and node.get("focused") is True)
                or rect is None or rect["width"] <= 0 or rect["height"] <= 0
                or vesktop_window_kind(rect, node.get("name")) != "main"):
            continue
        candidates.append(node["id"])

    if len(candidates) != 1 or candidates[0] != con_id:
        return None
    return {"event": "externalDiscordFocus", "conId": con_id}


def sway_criteria(
    target: str, con_id: int | None = None,
    browser_identity_id: str | None = None,
) -> str:
    scoped_identity = validate_browser_identity(browser_identity_id)
    if target == "social":
        if scoped_identity is not None:
            # A scoped browser identity cannot establish Social leadership
            # by constructing an arbitrary host-window command.
            raise ValueError("Scoped browser geometry requires verified host state")
        return '[title="QS_SOCIAL_MENU"]'
    if target == "discord":
        if scoped_identity is not None:
            raise ValueError("Browser identity cannot target Vesktop")
        if con_id is None or int(con_id) <= 0:
            raise ValueError("Discord commands require a discovered Sway con_id")
        return f'[con_id="{int(con_id)}"]'
    if target in BROWSER_SITES:
        if scoped_identity is not None:
            if type(con_id) is not int or con_id <= 0:
                raise ValueError("Identity browser commands require a verified Sway con_id")
            return f'[con_id="{con_id}"]'
        return f'[class="post-apollo-{target}"]'
    raise ValueError(f"Unknown sync target: {target}")


def build_sync_command(message: dict[str, Any]) -> str:
    target = str(message["target"])
    identity = validate_browser_identity(message.get("browserIdentityId"))
    if identity is not None:
        if target not in BROWSER_SITES:
            raise ValueError("Scoped browser sync cannot target Social or Vesktop")
        if message.get("windowClass") != browser_window_class(target, identity):
            raise ValueError("Stale or mismatched browser window class")
    if message.get("exactBrowserContext") is not None:
        cid = message.get("conId")
        if type(cid) is not int or cid <= 0 or target not in ("social", "desktop", *BROWSER_SITES):
            raise ValueError("Invalid exact external-window command")
        criteria = f'[con_id="{cid}"]'
        if message.get("focusOnly") is True:
            return f"{criteria} focus"
        if message.get("hideOnly") is True:
            return f"{criteria} move scratchpad"
    else:
        criteria = sway_criteria(target, message.get("conId"), identity)

    x = int(message["x"])
    y = int(message["y"])
    width = max(1, int(message["width"]))
    height = max(1, int(message["height"]))

    commands: list[str] = []

    # Discord's Sway titlebar can survive a completed/reused setup request:
    # do not treat "discordConfigured" in QML as compositor acknowledgment.
    # These operations are idempotent, and remain scoped to Vesktop. In
    # particular, a routine fast-follow with setup=False must remove the
    # titlebar and keep the client floating inside the Social slot.
    if target == "discord" or bool(message.get("setup", False)):
        commands.append(f"{criteria} floating enable")
        commands.append(f"{criteria} border none")

    commands.append(
        f"{criteria} resize set width {width} px height {height} px"
    )
    commands.append(
        f"{criteria} move absolute position {x} px {y} px"
    )

    if bool(message.get("focus", False)):
        commands.append(f"{criteria} focus")

    return "; ".join(commands)


SOCIAL_HEADER_RESERVE = 56


def header_pair_rect(rect: Any, rail: int, inset: int, *,
                     inverse: bool = False) -> dict[str, int] | None:
    """DW7c.2 exact v2 projection, no clamping or implicit v1 fallback.

    Inputs are logical compositor rectangles. Negative global coordinates
    are valid; malformed/nonintegral rectangles and insufficient space are
    not. This arithmetic alone does not admit or move a native actor.
    """
    keys = ("x", "y", "width", "height")
    if (not isinstance(rect, dict) or any(type(rect.get(k)) is not int for k in keys)
            or type(rail) is not int or not 40 <= rail <= 500
            or type(inset) is not int or not 0 <= inset <= 20):
        return None
    x, y, w, h = (rect[k] for k in keys)
    left, top = rail + inset, SOCIAL_HEADER_RESERVE + inset
    horizontal = rail + 2 * inset
    vertical = SOCIAL_HEADER_RESERVE + 2 * inset
    if inverse:
        guest = (x, y, w, h)
        host = (x - left, y - top, w + horizontal, h + vertical)
    else:
        host = (x, y, w, h)
        guest = (x + left, y + top, w - horizontal, h - vertical)
    if (host[2] < rail + 260 or host[3] < 260
            or guest[2] < 200 or guest[3] < 200):
        return None
    # Reject coordinates or extents that cannot fit native signed int boxes.
    for rx, ry, rw, rh in (host, guest):
        if any(not -(2**31) <= v <= 2**31 - 1
               for v in (rx, ry, rw, rh, rx + rw, ry + rh)):
            return None
    return dict(zip(keys, host if inverse else guest))


class OwnedHeaderIPC(SwayIPC):
    """Single connection; never replay a mutation on reconnect."""
    def connect(self) -> None:
        if self.sock is not None:
            raise ConnectionError("Owner connection already established")
        sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        try:
            sock.settimeout(1.0)
            sock.connect(self.socket_path())
        except BaseException:
            sock.close()
            raise
        self.sock = sock

    def request(self, message_type: int, payload: str = "") -> Any:
        if self.sock is None:
            raise ConnectionError("Owner connection lost")
        try:
            encoded = payload.encode("utf-8")
            self.sock.sendall(HEADER.pack(MAGIC, len(encoded), message_type) + encoded)
            magic, length, response_type = HEADER.unpack(self._recv_exact(HEADER.size))
            if magic != MAGIC or response_type != message_type or length > 16 * 1024 * 1024:
                raise ConnectionError("Invalid owner IPC response")
            return json.loads(self._recv_exact(length).decode("utf-8"))
        except (OSError, ValueError, ConnectionError):
            self.close()
            raise


class PendingOwnedGeometry(Exception):
    """Exact native actors still present, but one committed rectangle lags."""


class OwnedHeaderTransaction:
    """One explicit already-docked Discord transaction, not a redock owner.

    The future QML owner owns epoch/request IDs and placement. Never return
    an acknowledgement from cached data or a generic compositor status.
    A failed/uncertain transaction cannot be automatically retried.
    """
    def __init__(self, epoch: int, request_id: int, host_id: int, guest_id: int,
                 rail: int, inset: int, *, ipc=None, reserve=SOCIAL_HEADER_RESERVE) -> None:
        if (any(type(v) is not int or not 0 < v < 2**53
                for v in (epoch, request_id, host_id, guest_id))
                or host_id == guest_id or type(rail) is not int or not 40 <= rail <= 500
                or type(inset) is not int or not 0 <= inset <= 20
                or type(reserve) is not int or reserve not in (0, SOCIAL_HEADER_RESERVE)):
            raise ValueError("Invalid owner transaction")
        self.epoch, self.request_id = epoch, request_id
        self.host_id, self.guest_id = host_id, guest_id
        self.rail, self.inset = rail, inset
        self.reserve = reserve
        self.version = 1 if reserve == 0 else 2
        self.ipc = ipc if ipc is not None else OwnedHeaderIPC()
        self._token = secrets.token_hex(16)
        self.state = "NEW"
        self._may_own = False

    def _command(self, command: str) -> bool:
        reply = self.ipc.request(IPC_COMMAND, "stage_director_social " + command)
        return (isinstance(reply, list) and len(reply) == 1
                and isinstance(reply[0], dict) and reply[0].get("success") is True)

    def _owned(self, action: str) -> bool:
        return self._command(
            f"{action}_owned_v{self.version} {self.host_id} {self.guest_id} "
            f"{self.rail} {self.inset} {self.reserve} {self._token}")

    def _geometry(self, *, reserve=SOCIAL_HEADER_RESERVE, pending_ok=False):
        tree = self.ipc.request(IPC_GET_TREE)
        if not isinstance(tree, dict) or tree.get("type") != "root":
            raise ValueError("Invalid owner tree")
        nodes = list(walk_tree(tree))
        hosts = [n for n in nodes if n.get("name") == "QS_SOCIAL_MENU"
                 and n.get("visible") is True]
        guests = [n for n in nodes if is_vesktop_node(n) and n.get("visible") is True
                  and isinstance(n.get("rect"), dict)
                  and vesktop_window_kind(n["rect"], n.get("name")) == "main"]
        if len(hosts) != 1 or len(guests) != 1:
            return None
        h, g = hosts[0], guests[0]
        if (type(h.get("id")) is not int or h["id"] != self.host_id
                or type(g.get("id")) is not int or g["id"] != self.guest_id
                or h.get("shell") != "xdg_shell" or g.get("shell") != "xdg_shell"):
            return None
        host, guest = h.get("rect"), g.get("rect")
        # Use the same strict validation/minimum extents in both projections.
        projected = header_pair_rect(host, self.rail, self.inset)
        if projected is None:
            return None
        if reserve == 0:
            projected = dict(projected, y=projected["y"]-SOCIAL_HEADER_RESERVE,
                             height=projected["height"]+SOCIAL_HEADER_RESERVE)
        elif reserve != SOCIAL_HEADER_RESERVE:
            return None
        if (not isinstance(guest, dict) or
                any(type(guest.get(k)) is not int for k in projected)):
            return None
        if guest != projected:
            # Never return approximate or stale geometry as authority. An
            # established compositor pair can commit one actor before the
            # other during native motion; permit bounded read-only rechecks.
            if pending_ok:
                raise PendingOwnedGeometry
            return None
        return dict(host), dict(guest)

    def _hold(self) -> None:
        self.state = "HOLD"

    def _lost(self) -> None:
        self.state = "UNCERTAIN" if self._may_own else "HOLD"
        self.ipc.close()

    def begin(self, *, connected=False):
        if self.state != "NEW":
            return None
        self._hold()
        try:
            if not connected:
                self.ipc.connect()
            capability = "legacy-owner-v1" if self.version == 1 else "header-owner-v2"
            if not self._command("supports " + capability) or self._geometry(reserve=self.reserve) is None:
                self.ipc.close()
                return None
            # An interrupted reply may conceal a successful admission.
            self._may_own = True
            if not self._owned("pair"):
                self._may_own = False
                self.ipc.close()
                return None
            self.state = "ACTIVE"
            return self.receipt()
        except (OSError, ValueError, ConnectionError, TypeError, KeyError):
            self._lost()
            return None

    def receipt(self):
        if self.state != "ACTIVE":
            return None
        try:
            geometry = None
            for attempt in range(4):
                if not self._owned("status"):
                    self._hold()
                    return None
                try:
                    geometry = self._geometry(reserve=self.reserve, pending_ok=True)
                except PendingOwnedGeometry:
                    # Status remains exact, but the committed boxes can
                    # straddle a compositor transaction. Never re-pair,
                    # write geometry, or issue a stale receipt. A mismatch
                    # that survives this short observation window is HOLD.
                    if not self._owned("status") or attempt == 3:
                        self._hold()
                        return None
                    time.sleep(.02)
                    continue
                if geometry is None or not self._owned("status"):
                    self._hold()
                    return None
                break
            host, guest = geometry
            return dict(protocol="legacy-v1" if self.version == 1 else "header-v2",
                        active=True, epoch=self.epoch,
                        requestId=self.request_id, hostId=self.host_id,
                        guestId=self.guest_id, rail=self.rail, inset=self.inset,
                        reserve=self.reserve, host=host, guest=guest)
        except (OSError, ValueError, ConnectionError, TypeError, KeyError):
            self._lost()
            return None

    def clear(self, *, keep_connection=False) -> bool:
        # Only the original connection may clear. Never clear globally or
        # silently replace a transaction after transport loss.
        if self.state not in ("ACTIVE", "HOLD") or not self._may_own:
            return False
        try:
            cleared = self._owned("clear")
            self.state = "CLOSED" if cleared else "HOLD"
            self._may_own = False
            if not cleared or not keep_connection:
                self.ipc.close()
            return cleared
        except (OSError, ValueError, ConnectionError):
            self._lost()
            return False


class Bridge:
    def __init__(self, interval_seconds: float, *, header_candidate: bool = False,
                 owned_legacy_candidate: bool = False,
                 prefer_owned_legacy: bool = False) -> None:
        if (type(header_candidate) is not bool or type(owned_legacy_candidate) is not bool
                or (header_candidate and owned_legacy_candidate)):
            raise ValueError("Invalid Social header candidate")
        if type(prefer_owned_legacy) is not bool or (prefer_owned_legacy and (header_candidate or owned_legacy_candidate)):
            raise ValueError("Invalid live ownership mode")
        self.prefer_owned_legacy = prefer_owned_legacy
        self.live_owner = None
        self.live_owner_key = None
        self.live_owner_hold = False
        self.live_owner_serial = 0
        self.live_owner_retry_at = 0.0
        self.live_owner_probe_at = 0.0
        self.live_owner_unsupported = False
        self.live_header_transport = None
        self.live_header_pending = deque()
        self.live_header_lock = threading.Lock()
        self.live_header_sequence = 0
        self.live_header_request = 0
        self.live_header_context_lost = threading.Event()
        self.owned_legacy_candidate = owned_legacy_candidate
        self.legacy_owner = None
        self.legacy_owner_phase = "IDLE"
        # Construction-only witness. CLI/main remain v1; run() refuses this
        # candidate until the QML/desktop owner can coordinate geometry.
        self.header_candidate = header_candidate
        self.interval = max(0.001, interval_seconds)

        self.poll_ipc = SwayIPC()
        self.command_ipc = SwayIPC()
        # Event subscription is separate from high-frequency geometry reads.
        # It stays active when Social is closed, without polling get_tree.
        self.event_ipc = SwayIPC()
        self.focus_verify_ipc = SwayIPC()
        self.native_pair_ipc = SwayIPC()
        self.native_pair_key = None
        self.native_pair_probe_at = 0.0
        self.native_pair_retry_at = 0.0
        self.stdout_lock = threading.Lock()

        self.stop_event = threading.Event()
        self.watch_event = threading.Event()
        self.sample_event = threading.Event()
        self.command_event = threading.Event()

        self.command_lock = threading.Lock()
        # The execution lock spans dequeue through the IPC reply. The
        # candidate gate can close without waiting on a scoped IPC read.
        self.command_execution_lock = threading.Lock()
        self.command_frozen = threading.Event()
        self.pending_sync: dict[str, dict[str, Any]] = {}
        self.immediate_commands: deque[str] = deque()

        self.last_snapshot: dict[str, Any] | None = None

        # Shared-geometry constants supplied by MessagingW.qml.
        self.app_selector_width = 110
        self.contact_list_width = 200
        self.discord_gap = 0
        self.discord_inset = 1
        self.minimum_shared_width = 311
        self.minimum_shared_height = 260

        # Fast-follow is active only after the real Discord window is ready.
        self.discord_selected = False
        self.discord_ready = False
        # Social confirms Vesktop's initial dock before it can lead moves.
        self.discord_docked = False
        self.x_selected = False
        self.x_ready = False
        # Browser windows may lead only after Social verified their Sway
        # placement; a transient splash/scratchpad rectangle cannot lead.
        self.x_docked = False
        self.browser_site = "x"
        # Scoped identity discovery is passive until a separate operator-
        # approved host integration can coordinate the saved identity and
        # exact browser process. Never infer it from an account nickname.
        self.browser_identity_id: str | None = None
        self.scoped_browser_con_id: int | None = None
        self.browser_exact_enabled = False
        self.browser_header_reserve = 0
        self.exact_browser_con_id = None
        self.exact_browser_host_id = None
        self.desktop_profile = None
        self.desktop_seen = None
        self.desktop_host_id = None
        self.desktop_ready = self.desktop_docked = False

        # Discord's runtime identity is learned from Sway. Never assume one
        # app_id spelling: current Vesktop may be native Wayland or XWayland.
        self.discord_con_id: int | None = None
        self.discord_visible = False
        self.discord_kind = ""
        self.discord_show_requested = False
        self.discord_show_focus = True
        # A main BrowserWindow that Electron has never shown must not be
        # treated as a Social-managed hidden/scratchpad window. During cold
        # startup Vesktop creates the main window hidden before appLoaded.
        self.discord_main_seen_visible: set[int] = set()
        self.discord_reveal_attempted_con_id: int | None = None

    def freeze_geometry_commands(self, *, timeout=1.0):
        """Single owner thread: close admission and wait for in-flight IPC.

        Timeout leaves the gate closed. It never grants concurrent mutation
        authority or permission to replay discarded work.
        """
        if not self.owned_legacy_candidate:
            return False
        self.command_frozen.set()
        if not self.command_execution_lock.acquire(timeout=timeout):
            return False
        try:
            with self.command_lock:
                self.pending_sync.clear()
                self.immediate_commands.clear()
            return True
        finally:
            self.command_execution_lock.release()

    def resume_geometry_commands(self, *, timeout=1.0):
        # Called only after explicit owner restoration. A fresh V1 receipt
        # is required; the candidate cannot resume from HOLD/TRANSFERRED.
        if (not self.owned_legacy_candidate or not self.command_frozen.is_set()
                or self.legacy_owner_phase != "OWNED"):
            return False
        if not self.command_execution_lock.acquire(timeout=timeout):
            return False
        try:
            if self.legacy_owner is None or self.legacy_owner.receipt() is None:
                self.legacy_owner_phase = "HOLD"
                return False
            with self.command_lock:
                self.pending_sync.clear()
                self.immediate_commands.clear()
                self.command_frozen.clear()
            return True
        finally:
            self.command_execution_lock.release()

    def establish_owned_legacy(self, epoch: int, request_id: int,
                               host_id: int, guest_id: int, *, ipc=None):
        """Explicit candidate admission; production poll loop is not enabled."""
        if (not self.owned_legacy_candidate or self.legacy_owner_phase != "IDLE"
                or not self.discord_selected or not self.discord_ready
                or not self.discord_docked or self.discord_kind != "main"
                or self.x_selected or self.native_pair_key is not None):
            return None
        tx = OwnedHeaderTransaction(epoch, request_id, host_id, guest_id,
                                    self.app_selector_width + self.discord_gap,
                                    self.discord_inset, ipc=ipc, reserve=0)
        self.legacy_owner = tx
        self.legacy_owner_phase = "HOLD"
        ack = tx.begin()
        if ack is None:
            return None
        self.legacy_owner_phase = "OWNED"
        return ack

    def take_owned_legacy(self):
        """Transfer the same Python object once, never its token over JSON."""
        if self.legacy_owner_phase != "OWNED" or self.legacy_owner is None:
            return None
        if not self.freeze_geometry_commands():
            self.legacy_owner_phase = "HOLD"
            return None
        if self.legacy_owner.receipt() is None:
            self.legacy_owner_phase = "HOLD"
            return None
        tx = self.legacy_owner
        self.legacy_owner = None
        self.legacy_transfer_key = (tx.host_id, tx.guest_id, tx.rail, tx.inset)
        self.legacy_transfer_ipc = tx.ipc
        self.legacy_owner_phase = "TRANSFERRED"
        return tx

    def accept_restored_legacy(self, transport):
        """Accept only the completed transport's fresh V1 transaction."""
        if self.legacy_owner_phase != "TRANSFERRED" or transport.phase != "CLOSED":
            return None
        tx = transport.take_restored_legacy()
        if (tx is None or tx.reserve != 0 or tx.ipc is not self.legacy_transfer_ipc
                or (tx.host_id, tx.guest_id, tx.rail, tx.inset) != self.legacy_transfer_key):
            self.legacy_owner_phase = "HOLD"
            return None
        ack = tx.receipt()
        if ack is None:
            self.legacy_owner_phase = "HOLD"
            return None
        self.legacy_owner = tx
        self.legacy_owner_phase = "OWNED"
        return ack

    def new_owned_header_transaction(self, epoch: int, request_id: int,
                                     host_id: int, guest_id: int, *, ipc=None):
        # Construction-only candidate entry point, never exposed on stdin
        # or invoked by the production polling/legacy follower.
        if (not self.header_candidate or not self.discord_selected
                or not self.discord_ready or not self.discord_docked
                or self.discord_kind != "main" or self.x_selected):
            raise RuntimeError("No coordinated Discord header candidate")
        return OwnedHeaderTransaction(epoch, request_id, host_id, guest_id,
                                      self.app_selector_width + self.discord_gap,
                                      self.discord_inset, ipc=ipc)

    def select_browser_scope(
        self, site: str, identity_id: str | None,
    ) -> None:
        """Select one exact browser namespace, with no provider actuation."""
        identity = validate_browser_identity(identity_id)
        if identity is not None and site not in BROWSER_SITES:
            raise ValueError("Invalid scoped browser site")
        selected_site = site if site in BROWSER_SITES else "x"
        if (self.browser_identity_id != identity
                or ((identity is not None or self.browser_exact_enabled) and self.browser_site != selected_site)):
            # Never carry old dock/readiness or a browser/Social follower
            # command into another identity. Discord's commands are owned by
            # the separate Vesktop path and must be retained.
            self.x_ready = False
            self.x_docked = False
            self.scoped_browser_con_id = None
            self.exact_browser_con_id = None
            with self.command_lock:
                for target in (*BROWSER_SITES, "social"):
                    self.pending_sync.pop(target, None)
                self.immediate_commands = deque(
                    c for c in self.immediate_commands
                    if not c.startswith('[class="post-apollo-')
                )
            self.last_snapshot = None
        self.browser_site = selected_site
        self.browser_identity_id = identity

    @staticmethod
    def rect_equal(a: dict[str, int] | None, b: dict[str, int] | None) -> bool:
        return bool(a and b) and (
            a["x"] == b["x"]
            and a["y"] == b["y"]
            and a["width"] == b["width"]
            and a["height"] == b["height"]
        )

    def shared_from_discord(self, rect: dict[str, int], top: int = 0) -> dict[str, int]:
        discord_width = max(
            self.contact_list_width + 1,
            int(rect["width"]),
        )

        width = (
            self.app_selector_width
            + self.discord_gap
            + discord_width
            + (self.discord_inset * 2)
        )
        height = max(
            self.minimum_shared_height,
            int(rect["height"]) + (self.discord_inset * 2) + top,
        )

        return {
            "x": (
                int(rect["x"])
                - self.app_selector_width
                - self.discord_gap
                - self.discord_inset
            ),
            "y": int(rect["y"]) - self.discord_inset - top,
            "width": max(self.minimum_shared_width, width),
            "height": height,
        }

    def discord_from_shared(self, shared: dict[str, int], top: int = 0) -> dict[str, int]:
        return {
            "x": (
                int(shared["x"])
                + self.app_selector_width
                + self.discord_gap
                + self.discord_inset
            ),
            "y": int(shared["y"]) + self.discord_inset + top,
            "width": max(
                1,
                int(shared["width"])
                - self.app_selector_width
                - self.discord_gap
                - (self.discord_inset * 2),
            ),
            "height": max(
                1,
                int(shared["height"])
                - (self.discord_inset * 2) - top,
            ),
        }

    def native_command(self, command: str) -> bool:
        try:
            result = self.native_pair_ipc.request(IPC_COMMAND, command)
            return (isinstance(result, list) and len(result) == 1
                    and isinstance(result[0], dict)
                    and result[0].get("success") is True)
        except (OSError, ConnectionError, ValueError, json.JSONDecodeError):
            self.native_pair_ipc.close()
            return False

    def enqueue_live_header(self, message):
        """Only the poll thread executes native owner operations."""
        if not self.prefer_owned_legacy:
            return False
        operation, envelope = message.get("operation"), message.get("envelope")
        if (operation not in ("probe","releaseLegacy","redockV2","admit",
                             "heartbeat","revoke","restoreLegacy","cancelLegacy")
                or not isinstance(envelope,dict)):
            return False
        with self.live_header_lock:
            if self.live_header_pending:
                return False
            self.live_header_pending.append((operation,envelope))
        self.sample_event.set()
        return True

    def dispatch_live_header(self, operation, envelope):
        """Poll-thread-only transaction; retain the existing V1 owner socket."""
        reply=dict(event="headerOwnerReply",operation=operation,ok=False,
                   **{k:envelope.get(k) for k in ("epoch","requestId","sequence")})
        key=tuple(envelope.get(k) for k in ("hostId","guestId","rail","inset"))
        seq,request,epoch=(envelope.get(k) for k in ("sequence","requestId","epoch"))
        if (not self.prefer_owned_legacy or self.live_owner_hold
                or self.live_header_context_lost.is_set()
                or any(type(v) is not int or not 0<v<2**53 for v in (seq,request,epoch))
                or seq<=self.live_header_sequence
                or any(type(v) is not int for v in key)
                or key!=self.live_owner_key):
            return reply
        self.live_header_sequence=seq
        try:
            if operation=="probe":
                if (self.live_header_transport is not None or request<=self.live_header_request
                        or self.live_owner is None or not self.discord_selected
                        or not self.discord_ready or not self.discord_docked
                        or self.discord_kind!="main" or self.x_selected):
                    return reply
                self.command_frozen.set()
                if not self.command_execution_lock.acquire(timeout=1.0):
                    raise ValueError("live command barrier timeout")
                try:
                    with self.command_lock:
                        self.pending_sync.clear()
                        self.immediate_commands.clear()
                    ack=self.live_owner.receipt()
                    if (ack is None or ack["host"]!=envelope.get("host")
                            or ack["guest"]!=envelope.get("guest")):
                        raise ValueError("stale legacy receipt")
                    from SocialExternalHeaderTransport import OwnerTransport
                    self.live_header_transport=OwnerTransport(legacy_owner=self.live_owner)
                    self.live_owner=None
                    self.live_header_request=request
                finally:
                    self.command_execution_lock.release()
            t=self.live_header_transport
            if t is None:
                return reply
            result=t.dispatch(operation,envelope)
            if self.live_header_context_lost.is_set():
                raise ValueError("owner context lost")
            if t.phase=="CLOSED":
                tx=t.take_restored_legacy()
                ack=tx.receipt() if tx is not None else None
                if (ack is None or tx.reserve!=0
                        or (tx.host_id,tx.guest_id,tx.rail,tx.inset)!=key):
                    raise ValueError("restored owner refused")
                self.live_owner=tx
                self.live_header_transport=None
                self.live_owner_probe_at=time.monotonic()+.15
                with self.command_lock:
                    self.pending_sync.clear()
                    self.immediate_commands.clear()
                    self.command_frozen.clear()
                result["legacyReturned"]=True
            elif t.phase=="HOLD" or result.get("ok") is not True:
                raise ValueError("live owner operation refused")
            return dict(result,event="headerOwnerReply")
        except (OSError,ConnectionError,ValueError,TypeError,KeyError,RuntimeError):
            self.live_owner_hold=True
            self.command_frozen.set()
            return reply

    def service_live_header(self):
        with self.live_header_lock:
            item=self.live_header_pending.popleft() if self.live_header_pending else None
        if item is not None:
            reply=self.dispatch_live_header(*item)
            with self.stdout_lock:
                print(json.dumps(reply,separators=(",",":")),flush=True)

    def new_live_owner_ipc(self):
        return OwnedHeaderIPC()

    def release_live_owner(self):
        tx = self.live_owner
        if tx is None:
            return not self.live_owner_hold
        # Exact conditional release on the original connection only.
        # If the view disappeared, native revocation may already have
        # happened. Prove absence before allowing legacy work again.
        try:
            if tx.clear(keep_connection=True):
                tx.ipc.close()
                self.live_owner = self.live_owner_key = None
                self.live_owner_hold = False
                return True
            # clear() closes on refusal; use a new read-only connection,
            # never a replayed clear. A different current pair is HOLD.
            probe = self.new_live_owner_ipc()
            try:
                probe.connect()
                reply = probe.request(IPC_COMMAND, "stage_director_social status")
                absent = (isinstance(reply,list) and len(reply)==1
                          and isinstance(reply[0],dict)
                          and reply[0].get("success") is False
                          and reply[0].get("error")=="Stage Director Social has no current native pair")
            finally:
                probe.close()
            if absent:
                self.live_owner = self.live_owner_key = None
                self.live_owner_hold = False
                return True
        except (OSError, ConnectionError, ValueError, TypeError, KeyError):
            pass
        self.live_owner_hold = True
        return False

    def update_live_owned_legacy(self, key, snapshot, now):
        """Return True/False for owned lane, None only for pre-admission legacy compatibility."""
        if self.live_owner is not None:
            if key != self.live_owner_key:
                if not self.release_live_owner():
                    return False
            else:
                if self.live_owner_hold:
                    return False
                if now >= self.live_owner_probe_at:
                    self.live_owner_probe_at = now + .15
                    try:
                        # During native motion V1 rectangles can be sampled
                        # between commits. Status, not a geometry mismatch,
                        # governs the established legacy pairing.
                        if not self.live_owner._owned("status"):
                            self.live_owner_hold = True
                            return False
                    except (OSError, ConnectionError, ValueError, TypeError):
                        self.live_owner_hold = True
                        return False
                return True
        if self.live_owner_hold:
            return False
        if key is None:
            return None
        if self.native_pair_key is not None:
            # Already admitted via legacy compatibility; never claim it.
            snapshot["ownedLegacyReason"] = ("COMPOSITOR_UNSUPPORTED"
                if self.live_owner_unsupported else "LEGACY_PAIR")
            return None
        if now < self.live_owner_retry_at:
            return False
        hid,gid,rail,inset = key
        host = (snapshot.get("social") or {}).get("rect")
        guest = (snapshot.get("discord") or {}).get("rect")
        expected = header_pair_rect(host,rail,inset)
        # Small legacy layouts remain supported without owned admission.
        if expected is None:
            snapshot["ownedLegacyReason"] = "SLOT_TOO_SMALL"
            return None
        expected = dict(expected,y=expected["y"]-SOCIAL_HEADER_RESERVE,
                        height=expected["height"]+SOCIAL_HEADER_RESERVE)
        if guest != expected:
            return False
        ipc = self.new_live_owner_ipc()
        try:
            ipc.connect()
            reply = ipc.request(IPC_COMMAND,"stage_director_social supports legacy-owner-v1")
            if not (isinstance(reply,list) and len(reply)==1 and isinstance(reply[0],dict)):
                raise ValueError("invalid capability reply")
            if reply[0].get("success") is False:
                # Older compositor explicitly rejects the read-only probe.
                self.live_owner_unsupported = True
                snapshot["ownedLegacyReason"] = "COMPOSITOR_UNSUPPORTED"
                ipc.close()
                return None
            if reply[0].get("success") is not True:
                raise ValueError("invalid capability result")
            self.live_owner_unsupported = False
            self.live_owner_serial += 1
            tx = OwnedHeaderTransaction(1,self.live_owner_serial,hid,gid,rail,inset,ipc=ipc,reserve=0)
            # Drain the ordinary queue before the first owned mutation.
            # Serialize with command execution, discard stale geometry.
            if not self.command_execution_lock.acquire(timeout=1.0):
                ipc.close()
                self.live_owner_retry_at = now + .35
                return False
            try:
                with self.command_lock:
                    self.pending_sync.pop("social",None)
                    self.pending_sync.pop("discord",None)
                self.live_owner,self.live_owner_key = tx,key
                ack=tx.begin(connected=True)
            finally:
                self.command_execution_lock.release()
            if ack is None:
                self.live_owner_hold=True
                return False
            self.live_owner_probe_at=now+.15
            return True
        except (OSError, ConnectionError, ValueError, TypeError, KeyError):
            ipc.close()
            self.live_owner_retry_at=now+.35
            if self.live_owner is not None:
                self.live_owner_hold=True
            return False

    def update_native_pair(self, snapshot: dict[str, Any]) -> bool:
        """Only native-pair an already verified, visible, docked XDG main."""
        if self.owned_legacy_candidate:
            # Candidate ownership is explicit; never run legacy auto-admission.
            return False
        social = snapshot.get("social") or {}
        discord = snapshot.get("discord") or {}
        hid, gid = social.get("conId"), discord.get("conId")
        rail = self.app_selector_width + self.discord_gap
        inset = self.discord_inset
        ready = (
            self.discord_selected and self.discord_ready and self.discord_docked
            and self.discord_kind == "main"
            and social.get("visible") is True
            and discord.get("visible") is True
            and social.get("shell") == "xdg_shell"
            and discord.get("shell") == "xdg_shell"
            and type(hid) is int and hid > 0
            and type(gid) is int and gid > 0 and hid != gid
            and 40 <= rail <= 500 and 0 <= inset <= 20)
        # The reserve belongs to pair identity. V1 keys retain their exact
        # established shape. Candidate is never negotiated from app identity.
        key = ((hid, gid, rail, inset, SOCIAL_HEADER_RESERVE)
               if self.header_candidate else (hid, gid, rail, inset)) if ready else None
        if self.prefer_owned_legacy:
            snapshot["ownedLegacyReason"] = ("XDG_REQUIRED"
                if social.get("visible") is True and discord.get("visible") is True
                and (social.get("shell") != "xdg_shell" or discord.get("shell") != "xdg_shell")
                else "WAITING_FOR_OWNER")
            if self.live_header_transport is not None or self.live_header_context_lost.is_set():
                if self.live_header_context_lost.is_set() or key!=self.live_owner_key:
                    self.live_owner_hold=True
                    self.command_frozen.set()
                snapshot["ownedLegacyState"]="HOLD" if self.live_owner_hold else "TRANSITION"
                return not self.live_owner_hold
            owned = self.update_live_owned_legacy(key,snapshot,time.monotonic())
            if owned is not None:
                snapshot["ownedLegacyState"] = ("HOLD" if self.live_owner_hold else
                    "OWNED" if owned else "WAIT")
                return owned
            snapshot["ownedLegacyState"] = "LEGACY"
        if self.native_pair_key is not None and key != self.native_pair_key:
            self.native_command("stage_director_social clear")
            self.native_pair_key = None
        if key is None:
            return False
        now = time.monotonic()
        if key == self.native_pair_key:
            if now >= self.native_pair_probe_at:
                self.native_pair_probe_at = now + 0.15
                if not self.native_command("stage_director_social status"):
                    self.native_pair_key = None
                    self.native_pair_retry_at = now + 0.35
                    return False
            return True
        if now < self.native_pair_retry_at:
            return False
        host_rect = social.get("rect")
        if not isinstance(host_rect, dict):
            return False
        expected = (header_pair_rect(host_rect, rail, inset)
                    if self.header_candidate else self.discord_from_shared(host_rect))
        guest_rect = discord.get("rect")
        if self.header_candidate:
            # Exact integral forward and inverse evidence, before capability
            # probing. A legacy or malformed slot is never sent as v2.
            if (expected is None or header_pair_rect(guest_rect, rail, inset, inverse=True)
                    != host_rect or guest_rect != expected):
                return False
            if not self.native_command("stage_director_social supports header-v2"):
                self.native_pair_retry_at = now + 3.0
                return False
            command = (f"stage_director_social pair_v2 {hid} {gid} {rail} {inset} "
                       f"{SOCIAL_HEADER_RESERVE}")
        else:
            if not self.rect_equal(guest_rect, expected):
                return False
            command = f"stage_director_social pair {hid} {gid} {rail} {inset}"
        if not self.native_command(command):
            # Older SwayPX or XWayland keep the established 8 ms fallback.
            self.native_pair_retry_at = now + 3.0
            return False
        self.native_pair_key = key
        self.native_pair_probe_at = now + 0.15
        with self.command_lock:
            self.pending_sync.pop("social", None)
            self.pending_sync.pop("discord", None)
        print("Stage Director Social native pair active", file=sys.stderr,
              flush=True)
        return True

    def fast_follow(self, snapshot: dict[str, Any]) -> dict[str, Any]:
        """
        Move the follower directly inside the helper.

        This removes the old:
            Python -> QML -> Python -> Sway
        round trip from live Mod-move/resize operations.

        The focused member is the geometry leader. Commands are still
        coalesced by queue_sync(), so old follower positions cannot build up.
        """
        snapshot["fastLeader"] = None
        snapshot["shared"] = None
        snapshot["browserGeometryContext"] = None
        snapshot["desktopGeometryContext"] = None
        # Candidate geometry must not fall back to the v1 follower.
        # Coordinated redock/downgrade belongs to the future owner transaction.
        if (self.header_candidate or self.owned_legacy_candidate
                or self.live_owner_hold or self.live_header_transport is not None
                or snapshot.get("nativeStageDirector") is True):
            return snapshot

        # Only one external app is selected at a time. Keep the Vesktop
        # path unchanged while allowing the same fast-follow for X.
        guest_id = (
            "discord" if self.discord_selected and self.discord_ready and self.discord_docked else
            self.browser_site if self.x_selected and self.x_ready and self.x_docked else
            "desktop" if self.desktop_profile and self.desktop_ready and self.desktop_docked else ""
        )
        if not guest_id:
            return snapshot

        # Passive scoped discovery is safe. Geometry leadership is NOT:
        # the live host still launches the legacy classes and cannot yet
        # certify an identity-scoped provider as the selected account.
        if self.x_selected and self.browser_identity_id is not None and not self.browser_exact_enabled:
            return snapshot

        exact_browser = self.x_selected and self.browser_exact_enabled
        exact_desktop = guest_id=="desktop"
        exact_context = self.exact_external_context() if exact_browser or exact_desktop else None
        top = exact_context[4] if exact_context else 0
        social = snapshot.get("exactSocial") if exact_browser or exact_desktop else snapshot.get("social")
        discord = snapshot.get("exactBrowser", {}).get(guest_id) if exact_browser else snapshot.get(guest_id)
        if (exact_browser or exact_desktop) and (not exact_context or not social or not discord
                or social["conId"]!=exact_context[3] or discord["conId"]!=exact_context[2]):
            return snapshot

        if not social or not discord:
            return snapshot

        # Hidden scratchpad clients are discoverable for exact con_id control,
        # but they are not allowed to lead shared geometry until shown.
        if guest_id == "discord" and not bool(discord.get("visible", False)):
            return snapshot

        social_rect = social.get("rect")
        discord_rect = discord.get("rect")

        if not social_rect or not discord_rect:
            return snapshot

        if exact_browser:
            snapshot["browserGeometryContext"] = exact_context
        if exact_desktop:
            snapshot["desktopGeometryContext"] = exact_context
        discord_focused = bool(discord.get("focused", False))
        social_focused = bool(social.get("focused", False))

        if discord_focused and not social_focused:
            shared = self.shared_from_discord(discord_rect, top)

            desired_social = {
                "x": shared["x"],
                "y": shared["y"],
                "width": shared["width"],
                "height": shared["height"],
            }

            snapshot["fastLeader"] = guest_id
            snapshot["shared"] = shared

            if not self.rect_equal(social_rect, desired_social):
                self.queue_sync({
                    "op": "sync",
                    "target": "social",
                    **desired_social,
                    "focus": False,
                    "setup": False,
                }, **({"internal": True} if exact_browser or exact_desktop else {}))

            return snapshot

        if social_focused and not discord_focused:
            shared = {
                "x": int(social_rect["x"]),
                "y": int(social_rect["y"]),
                "width": max(
                    self.minimum_shared_width,
                    int(social_rect["width"]),
                ),
                "height": max(
                    self.minimum_shared_height,
                    int(social_rect["height"]),
                ),
            }
            desired_discord = self.discord_from_shared(shared, top)

            snapshot["fastLeader"] = "social"
            snapshot["shared"] = shared

            if not self.rect_equal(discord_rect, desired_discord):
                self.queue_sync({
                    "op": "sync",
                    "target": guest_id,
                    **desired_discord,
                    "focus": False,
                    "setup": False,
                }, **({"internal": True} if exact_browser or exact_desktop else {}))

            return snapshot

        return snapshot

    def exact_browser_context(self):
        if (not self.browser_exact_enabled or not self.x_selected or not self.x_ready
                or not self.exact_browser_con_id or not self.exact_browser_host_id):
            return None
        return (self.browser_site, self.browser_identity_id, self.exact_browser_con_id,
                self.exact_browser_host_id, self.browser_header_reserve)

    def exact_desktop_context(self):
        if not self.desktop_profile or not self.desktop_ready or not self.desktop_seen or not self.desktop_host_id:
            return None
        service,cid,pid,reserve=self.desktop_profile
        if cid!=self.desktop_seen:
            return None
        return ("desktop",service,cid,self.desktop_host_id,reserve,pid)

    def exact_external_context(self):
        return self.exact_browser_context() or self.exact_desktop_context()

    def queue_sync(self, message: dict[str, Any], *, internal=False) -> None:
        target = str(message.get("target", ""))

        if target not in ("social", "discord", "desktop", *BROWSER_SITES):
            return

        # Scoped browser commands need the active site, exact identity,
        # discovered container and matching XWayland class. They cannot
        # silently fall back to the legacy site-wide class selector.
        exact_context = self.exact_browser_context()
        if self.desktop_profile and target in ("desktop","social"):
            desktop_context=self.exact_desktop_context()
            if desktop_context:
                if not internal and message.get("desktopConId")!=desktop_context[2]:
                    return
                message=dict(message,exactBrowserContext=desktop_context,conId=desktop_context[3] if target=="social" else desktop_context[2])
            elif target=="desktop" or self.desktop_ready:
                return
        elif target=="desktop":
            return
        elif self.browser_exact_enabled and self.x_selected and target in ("social", *BROWSER_SITES):
            if exact_context:
                site, identity, guest, host, _ = exact_context
                if target not in ("social", site):
                    return
                if not internal and (message.get("browserConId") != guest or message.get("browserWindowClass") != browser_window_class(site, identity)):
                    return
                message = dict(message, exactBrowserContext=exact_context, conId=host if target=="social" else guest)
                message.pop("browserIdentityId", None)
                message.pop("windowClass", None)
            elif target != "social" or self.x_ready:
                return
        elif self.browser_identity_id is not None and self.x_selected:
            if (target != self.browser_site or not self.scoped_browser_con_id
                    or not self.x_ready
                    or message.get("browserIdentityId") != self.browser_identity_id
                    or message.get("windowClass") != browser_window_class(
                        self.browser_site, self.browser_identity_id)
                    or message.get("conId") != self.scoped_browser_con_id):
                return
        elif message.get("browserIdentityId") is not None:
            return

        if target == "discord":
            if not self.discord_con_id:
                return
            message = dict(message)
            message["conId"] = self.discord_con_id

        with self.command_lock:
            if self.command_frozen.is_set() or self.live_owner_hold:
                return
            if target == "social" and ((self.discord_selected and not self.discord_docked)
                    or (self.browser_exact_enabled and self.x_selected and not self.x_docked)
                    or (self.desktop_profile and not self.desktop_docked)):
                message = dict(message)
                message["focus"] = False
            previous = self.pending_sync.get(target)

            if previous is not None:
                # Never lose a one-shot setup/focus request when stale geometry
                # is replaced by a newer sample.
                message["setup"] = bool(
                    message.get("setup", False)
                    or previous.get("setup", False)
                )
                message["focus"] = bool(
                    message.get("focus", False)
                    or previous.get("focus", False)
                )

            # Latest geometry wins. This is the key to preventing a backlog of
            # stale follower positions while the user drags quickly.
            if (message.get("exactBrowserContext") is None and self.browser_identity_id is not None and self.x_selected
                    and target == self.browser_site):
                message["scopeIdentity"] = self.browser_identity_id
            if target == "social" and ((self.discord_selected and not self.discord_docked)
                    or (self.browser_exact_enabled and self.x_selected and not self.x_docked)
                    or (self.desktop_profile and not self.desktop_docked)):
                message["focus"] = False
            self.pending_sync[target] = message

        self.command_event.set()

    def queue_command(self, command: str) -> None:
        with self.command_lock:
            if self.command_frozen.is_set() or self.live_owner_hold:
                return
            self.immediate_commands.append(command)

        self.command_event.set()

    def stdin_loop(self) -> None:
        # Quickshell owns the write end of stdin. Its crash-safe restart
        # deliberately SIGKILLs the old shell, which closes that pipe.
        # EOF is therefore an owner-lifetime event, not an invitation for
        # this helper's independent 8 ms poll loop to run forever.
        try:
            self._read_stdin_commands()
        finally:
            self.stop_event.set()
            self.watch_event.clear()
            self.command_event.set()

    def _read_stdin_commands(self) -> None:
        for raw_line in sys.stdin:
            if self.stop_event.is_set():
                break

            raw_line = raw_line.strip()
            if not raw_line:
                continue

            try:
                message = json.loads(raw_line)
            except json.JSONDecodeError as exc:
                print(
                    f"invalid command JSON: {exc}",
                    file=sys.stderr,
                    flush=True,
                )
                continue

            op = message.get("op")

            if op == "headerOwner" and self.prefer_owned_legacy:
                if not self.enqueue_live_header(message):
                    self.live_header_context_lost.set()
                continue

            # The owner must defer context changes, not assume that a
            # rejected provider operation took effect.
            if self.prefer_owned_legacy and (self.live_header_transport is not None
                    or self.command_frozen.is_set()):
                if op not in ("watch","sample"):
                    self.live_header_context_lost.set()
                    self.sample_event.set()
                    continue

            if op == "watch":
                if bool(message.get("enabled", False)):
                    self.watch_event.set()
                    self.sample_event.set()
                else:
                    self.watch_event.clear()
                continue

            if op == "sample":
                self.sample_event.set()
                continue

            if op == "config":
                self.app_selector_width = int(
                    message.get("appSelectorWidth", self.app_selector_width)
                )
                self.contact_list_width = int(
                    message.get("contactListWidth", self.contact_list_width)
                )
                self.discord_gap = int(
                    message.get("discordGap", self.discord_gap)
                )
                self.discord_inset = int(
                    message.get("discordInset", self.discord_inset)
                )
                self.minimum_shared_width = int(
                    message.get(
                        "minimumSharedWidth",
                        self.minimum_shared_width,
                    )
                )
                self.minimum_shared_height = int(
                    message.get(
                        "minimumSharedHeight",
                        self.minimum_shared_height,
                    )
                )
                continue

            if op == "mode":
                try:
                    # Reject the entire mode message on malformed identity
                    # rather than silently falling back to the legacy lane.
                    scope_id = validate_browser_identity(
                        message.get("browserIdentityId"))
                    candidate = str(message.get("browserSite", "x"))
                    if scope_id is not None and candidate not in BROWSER_SITES:
                        raise ValueError("Invalid scoped browser site")
                except ValueError:
                    print("invalid scoped browser mode", file=sys.stderr, flush=True)
                    continue
                self.select_browser_scope(candidate, scope_id)
                self.discord_selected = bool(
                    message.get("discordSelected", False)
                )
                self.discord_ready = bool(
                    message.get("discordReady", False)
                )
                self.discord_docked = bool(
                    message.get("discordDocked", False)
                ) and self.discord_selected and self.discord_ready
                # Retire a queued host focus from the preceding native page;
                # otherwise its later resize can bury the provider startup.
                # Deliberate keyboard-selector focus after docking is intact.
                if self.discord_selected and not self.discord_docked:
                    with self.command_lock:
                        pending = self.pending_sync.get("social")
                        if pending:
                            pending["focus"] = False
                self.x_selected = bool(message.get("xSelected", False))
                reserve = message.get("browserHeaderReserve", 0)
                self.browser_exact_enabled = message.get("browserExact") is True and type(reserve) is int and reserve in (0, SOCIAL_HEADER_RESERVE)
                self.browser_header_reserve = reserve if self.browser_exact_enabled else 0
                self.x_ready = bool(message.get("xReady", False)) and (not self.browser_exact_enabled
                    or (self.exact_browser_con_id is not None and message.get("browserConId")==self.exact_browser_con_id))
                self.x_docked = (
                    bool(message.get("xDocked", False))
                    and self.x_selected and self.x_ready
                )
                desktop=message.get("desktopService")
                cid,pid,top=(message.get(k) for k in ("desktopConId","desktopPid","desktopHeaderReserve"))
                expected=(desktop,cid,pid,top) if (isinstance(desktop,str) and desktop in DESKTOP_SERVICES and type(cid) is int and cid>0
                    and type(pid) is int and pid>0 and type(top) is int and top in (0,56)
                    and not self.x_selected and not self.discord_selected) else None
                if expected!=self.desktop_profile:
                    self.desktop_profile=expected
                    self.desktop_seen=self.desktop_host_id=None
                    with self.command_lock:
                        self.pending_sync.pop("desktop",None)
                        self.pending_sync.pop("social",None)
                self.desktop_ready=bool(expected and message.get("desktopReady") is True and self.desktop_seen==cid)
                self.desktop_docked=self.desktop_ready and message.get("desktopDocked") is True
                continue

            if op == "sync":
                self.queue_sync(message)
                continue

            if op == "centerDiscord":
                if not self.discord_con_id:
                    self.sample_event.set()
                    continue
                # A late splash-centering request cannot resize/focus its
                # replacement main container or a switched-away provider.
                if (message.get("conId") != self.discord_con_id
                        or not self.discord_selected or self.discord_kind != "splash"
                        or not self.discord_visible):
                    continue
                x = int(message.get("x", 0))
                y = int(message.get("y", 0))
                width = max(1, int(message.get("width", 300)))
                height = max(1, int(message.get("height", 350)))
                criteria = sway_criteria("discord", self.discord_con_id)
                self.queue_command(
                    f'{criteria} floating enable; '
                    f'{criteria} border none; '
                    f'{criteria} resize set width {width} px height {height} px; '
                    f'{criteria} move absolute position {x} px {y} px'
                    + (f'; {criteria} focus' if message.get("focus") is True else "")
                )
                continue

            if op == "showDiscord":
                self.discord_show_requested = True
                self.discord_show_focus = bool(message.get("focus", True))
                self.discord_reveal_attempted_con_id = None
                self.sample_event.set()
                continue

            if op == "hideDiscord":
                self.discord_show_requested = False
                self.discord_reveal_attempted_con_id = None
                # Hide is a geometry-authority boundary, not just a visual
                # scratchpad move. Flush the prior guest/follower commands so
                # a queued resize cannot shrink Social after close/reopen.
                self.discord_ready = False
                self.discord_docked = False
                with self.command_lock:
                    self.pending_sync.pop("discord", None)
                    self.pending_sync.pop("social", None)
                if not self.discord_con_id:
                    self.sample_event.set()
                    continue
                if self.discord_visible:
                    criteria = sway_criteria("discord", self.discord_con_id)
                    self.queue_command(f'{criteria} move scratchpad')
                continue

            if op == "focusDiscord":
                if not self.discord_con_id:
                    self.sample_event.set()
                    continue
                criteria = sway_criteria("discord", self.discord_con_id)
                self.queue_command(
                    f'{criteria} floating enable; '
                    f'{criteria} border none; '
                    f'{criteria} focus'
                )
                continue

            if op == "hideExactDesktop":
                context=self.exact_desktop_context()
                if context and message.get("desktopConId")==context[2]:
                    self.desktop_docked=False
                    self.queue_sync({"op":"sync","target":"desktop","hideOnly":True},internal=True)
                continue

            if op == "hideExactBrowser":
                context=self.exact_browser_context()
                if context and message.get("browserConId")==context[2]:
                    self.x_docked=False
                    self.queue_sync({"op":"sync","target":context[0],"hideOnly":True},internal=True)
                continue

            if op == "focusX":
                if self.browser_exact_enabled and self.x_selected:
                    self.queue_sync({"op":"sync","target":self.browser_site,"focusOnly":True},internal=True)
                    continue
                # The legacy lane retains original one-class focus. For a
                # selected browser identity, even a confirmed con_id is not
                # permission for a focus transition until the host owns it.
                if self.browser_identity_id is not None:
                    self.sample_event.set()
                    continue
                self.queue_command(f'[class="post-apollo-{self.browser_site}"] focus')
                continue

            if op == "stop":
                self.stop_event.set()
                self.watch_event.set()
                self.command_event.set()
                break

    def prepare_initial_native_guest(self, message):
        """One exact visible scratchpad leaf normalization, then readback.

        Existing native owner admission remains unchanged. All checks and
        the single split-none mutation share the ordinary command lock;
        no global clear, focus change, unrelated group or blind retry.
        """
        cid = message.get("conId")
        try:
            first = exact_social_guest_wrap(
                self.command_ipc.request(IPC_GET_TREE), cid)
            if first is None or first[0] == "DIRECT":
                return True
            if first[0] != "WRAPPED":
                return False
            absent = self.command_ipc.request(IPC_COMMAND, "stage_director_social status")
            if not (isinstance(absent, list) and len(absent)==1
                    and isinstance(absent[0], dict) and absent[0].get("success") is False
                    and absent[0].get("error") == "Stage Director Social has no current native pair"):
                return False
            # Reobserve exact ancestry immediately before the one mutation.
            if exact_social_guest_wrap(self.command_ipc.request(IPC_GET_TREE), cid) != first:
                return False
            result = self.command_ipc.request(
                IPC_COMMAND, f'[con_id="{cid}"] split none')
            if not (isinstance(result,list) and len(result)==1
                    and isinstance(result[0],dict) and result[0].get("success") is True):
                return False
            expected = ("DIRECT", *first[1:])
            for attempt in range(4):
                current = exact_social_guest_wrap(self.command_ipc.request(IPC_GET_TREE), cid)
                if current == expected:
                    # The original exact host remained stationary during
                    # normalization. Derive the real V1 slot from that new
                    # observation, never the stale queued guest geometry.
                    host_rect = dict(zip(("x","y","width","height"), current[3]))
                    message.update(self.discord_from_shared(host_rect))
                    return True
                if current != first or attempt == 3:
                    return False
                time.sleep(.02)
            return False
        except (OSError, ConnectionError, ValueError, TypeError, KeyError):
            return False

    def execute_next_geometry_command(self) -> bool:
        """One queue item; serialize mutation with the owner transition barrier."""
        with self.command_execution_lock:
            command: str | None = None
            message = None

            with self.command_lock:
                if self.command_frozen.is_set() or self.live_owner_hold:
                    return False
                if self.immediate_commands:
                    command = self.immediate_commands.popleft()
                elif self.pending_sync:
                    # Take the newest intended geometry, never replaying
                    # an old provider's queued drag/focus after a switch.
                    _, message = self.pending_sync.popitem()
                    if message.get("exactBrowserContext") is not None:
                        context=message["exactBrowserContext"]
                        if context != self.exact_external_context():
                            return True
                        site,identity,guest,host,top=context[:5]
                        try:
                            tree=self.command_ipc.request(IPC_GET_TREE)
                            desktop_profile=(identity,guest,context[5],top) if site=="desktop" else None
                            fresh=snapshot_from_tree(tree, None if desktop_profile else identity,desktop_profile)
                            g=fresh.get("desktop") if desktop_profile else fresh.get("exactBrowser", {}).get(site)
                            h=fresh.get("exactSocial")
                            if not g or not h or g["conId"]!=guest or h["conId"]!=host:
                                return True
                            command=build_sync_command(message)
                            self.command_ipc.request(IPC_COMMAND,command)
                        except Exception as exc:
                            print(f"Exact external geometry failed: {exc}",file=sys.stderr,flush=True)
                        return True
                    if message.get("scopeIdentity") is not None:
                        identity = message["scopeIdentity"]
                        site = message.get("target")
                        cid = message.get("conId")
                        if (identity != self.browser_identity_id
                                or site != self.browser_site
                                or cid != self.scoped_browser_con_id
                                or not self.x_selected or not self.x_ready):
                            return True
                        # Keep the lock during last-moment Sway con_id
                        # verification + command execution: mode changes
                        # cannot overtake a scoped move.
                        try:
                            tree = self.command_ipc.request(IPC_GET_TREE)
                            exact = snapshot_from_tree(tree, identity).get(site)
                            if (not exact or exact.get("conId") != cid
                                    or exact.get("windowClass") !=
                                    message.get("windowClass")):
                                return True
                            command = build_sync_command(message)
                            self.command_ipc.request(IPC_COMMAND, command)
                        except Exception as exc:
                            print(f"Scoped browser geometry failed: {exc}",
                                  file=sys.stderr, flush=True)
                        return True
                    command = build_sync_command(message)

            if command is None or self.command_frozen.is_set() or self.live_owner_hold:
                return False

            try:
                if (message is not None and message.get("target") == "discord"
                        and self.prefer_owned_legacy and self.discord_selected
                        and self.discord_kind == "main" and self.discord_visible
                        and not self.discord_docked
                        and message.get("conId") == self.discord_con_id):
                    if not self.prepare_initial_native_guest(message):
                        return True
                    command = build_sync_command(message)
                self.command_ipc.request(IPC_COMMAND, command)
            except Exception as exc:
                print(
                    f"Sway command failed: {exc}",
                    file=sys.stderr,
                    flush=True,
                )
                time.sleep(0.01)
            return True

    def command_loop(self) -> None:
        while not self.stop_event.is_set():
            self.command_event.wait(0.1)
            self.command_event.clear()
            while not self.stop_event.is_set():
                if not self.execute_next_geometry_command():
                    break

    def emit_snapshot(self, force: bool = False) -> None:
        tree = self.poll_ipc.request(IPC_GET_TREE)
        snapshot = snapshot_from_tree(tree,self.browser_identity_id,self.desktop_profile)
        if self.desktop_profile:
            guest=snapshot.get("desktop"); host=snapshot.get("exactSocial")
            cid=guest and guest["conId"]; hid=host and host["conId"]
            if (cid,hid)!=(self.desktop_seen,self.desktop_host_id):
                self.desktop_seen,self.desktop_host_id=cid,hid
                self.desktop_ready=self.desktop_docked=False
                with self.command_lock:
                    self.pending_sync.pop("desktop",None); self.pending_sync.pop("social",None)

        if self.browser_exact_enabled and self.x_selected:
            guest=snapshot.get("exactBrowser", {}).get(self.browser_site)
            host=snapshot.get("exactSocial")
            guest_id=guest and guest["conId"]
            host_id=host and host["conId"]
            if guest_id!=self.exact_browser_con_id or host_id!=self.exact_browser_host_id:
                self.exact_browser_con_id,self.exact_browser_host_id=guest_id,host_id
                self.x_ready=self.x_docked=False
                with self.command_lock:
                    for target in (*BROWSER_SITES,"social"):
                        self.pending_sync.pop(target,None)
        if self.browser_identity_id is not None:
            active = snapshot.get(self.browser_site)
            current_con_id = (
                active.get("conId")
                if active and active.get("browserIdentityId")
                == self.browser_identity_id
                and active.get("windowClass")
                == browser_window_class(self.browser_site, self.browser_identity_id)
                else None
            )
            if current_con_id != self.scoped_browser_con_id:
                self.scoped_browser_con_id = current_con_id
                self.x_ready = False
                self.x_docked = False
                with self.command_lock:
                    for target in (*BROWSER_SITES, "social"):
                        self.pending_sync.pop(target, None)

        discord = snapshot.get("discord")
        if discord and int(discord.get("conId", 0)) > 0:
            new_con_id = int(discord["conId"])
            new_visible = bool(discord.get("visible", False))
            new_kind = str(discord.get("kind", ""))
            new_scratchpad_state = str(discord.get("scratchpadState", ""))

            # A splash->main replacement is a new geometry authority. Never
            # carry ready/docked state across container identity changes.
            if self.discord_con_id != new_con_id:
                self.discord_con_id = new_con_id
                self.discord_ready = False
                self.discord_docked = False
                with self.command_lock:
                    self.pending_sync.pop("discord", None)

            self.discord_visible = new_visible
            self.discord_kind = new_kind

            if new_kind == "main" and new_visible:
                self.discord_main_seen_visible.add(self.discord_con_id)

            if self.discord_show_requested:
                criteria = sway_criteria("discord", self.discord_con_id)

                if new_kind == "splash":
                    # Never force a hidden startup surface visible. Vesktop owns
                    # its own splash->main transition; QML only centers a splash
                    # after Sway reports it visible.
                    pass
                elif new_visible:
                    # First attachment is helper-owned, not a QML round trip.
                    # Derive the exact external-app slot from the live Social
                    # rectangle and snap this exact Vesktop con_id immediately.
                    # QML will only verify that the compositor reached it before
                    # arming bidirectional geometry leadership.
                    social = snapshot.get("social")
                    social_rect = social.get("rect") if social else None

                    if social_rect:
                        desired = self.discord_from_shared(social_rect)
                        self.queue_sync({
                            "op": "sync",
                            "target": "discord",
                            **desired,
                            "focus": self.discord_show_focus,
                            "setup": True,
                        })
                        self.discord_show_requested = False
                        self.discord_reveal_attempted_con_id = None
                    else:
                        # Social has not mapped yet. Keep the request armed and
                        # let the next sampled tree perform the real attachment.
                        self.sample_event.set()
                elif (new_scratchpad_state == "fresh"
                      or self.discord_con_id in self.discord_main_seen_visible):
                    # A fresh Quickshell helper may never have seen the still-
                    # running Vesktop main window visible: Sway's scratchpad
                    # flag survives that restart. Restore this exact con_id,
                    # never a hidden cold-start main (scratchpad_state=none).
                    # The old seen-visible fallback preserves same-run reuse.
                    # Reveal once, then wait for a visible snapshot before
                    # accepting its geometry or consuming the show request.
                    if self.discord_reveal_attempted_con_id != self.discord_con_id:
                        self.queue_command(f'{criteria} scratchpad show')
                        self.discord_reveal_attempted_con_id = self.discord_con_id
                else:
                    # Never launch or restore the provider from the geometry
                    # helper. MessagingW issues the single-instance Vesktop
                    # invocation on every Discord activation. A never-visible
                    # hidden main simply waits for Electron to map it.
                    pass
        else:
            if self.discord_con_id is not None:
                self.discord_ready = False
                self.discord_docked = False
                with self.command_lock:
                    self.pending_sync.pop("discord", None)
            self.discord_con_id = None
            self.discord_visible = False
            self.discord_kind = ""
            self.discord_reveal_attempted_con_id = None

            # No provider launch happens here. The QML activation path owns
            # start/restore; this helper only waits for and manages Sway nodes.

        snapshot["nativeStageDirector"] = self.update_native_pair(snapshot)
        snapshot = self.fast_follow(snapshot)

        if force or snapshot != self.last_snapshot:
            with self.stdout_lock:
                print(
                    json.dumps(snapshot, separators=(",", ":")),
                    flush=True,
                )
            self.last_snapshot = snapshot

    def external_activation_loop(self) -> None:
        """Sway focus events work while Social is closed; no idle tree poll."""
        try:
            while not self.stop_event.is_set():
                try:
                    subscribed = self.event_ipc.request(IPC_SUBSCRIBE, '["window"]')
                    if not isinstance(subscribed, dict) or subscribed.get("success") is not True:
                        raise ValueError("Sway window subscription refused")
                    while not self.stop_event.is_set():
                        event_type, event = self.event_ipc.read_event()
                        if (event_type != IPC_EVENT_WINDOW
                                or not isinstance(event, dict)
                                or event.get("change") != "focus"):
                            continue
                        # The event may describe a stale or spoofed container.
                        # Re-read the compositor tree and require a unique
                        # currently focused, visible Vesktop *main* window.
                        tree = self.focus_verify_ipc.request(IPC_GET_TREE)
                        activation = verified_external_vesktop_focus(event, tree)
                        if activation is not None:
                            with self.stdout_lock:
                                print(json.dumps(activation, separators=(",", ":")),
                                      flush=True)
                except (OSError, ConnectionError, ValueError, json.JSONDecodeError):
                    self.event_ipc.close()
                    self.focus_verify_ipc.close()
                    self.stop_event.wait(0.5)
        finally:
            self.event_ipc.close()
            self.focus_verify_ipc.close()

    def poll_loop(self) -> None:
        next_sample = time.monotonic()

        while not self.stop_event.is_set():
            if self.prefer_owned_legacy:
                self.service_live_header()
            watching = self.watch_event.is_set()
            forced = self.sample_event.is_set()

            if not watching and not forced:
                time.sleep(0.01)
                next_sample = time.monotonic()
                continue

            if forced:
                self.sample_event.clear()

            try:
                self.emit_snapshot(force=True)
            except Exception as exc:
                print(
                    f"Sway geometry read failed: {exc}",
                    file=sys.stderr,
                    flush=True,
                )
                time.sleep(0.02)

            if not watching:
                continue

            next_sample += self.interval
            delay = next_sample - time.monotonic()

            if delay > 0:
                time.sleep(delay)
            else:
                # If one sample ran long, do not accumulate timing debt.
                next_sample = time.monotonic()

    def run(self) -> None:
        if self.header_candidate or self.owned_legacy_candidate:
            raise RuntimeError("Social header candidate requires coordinated owner activation")
        stdin_thread = threading.Thread(
            target=self.stdin_loop,
            name="stdin",
            daemon=True,
        )
        command_thread = threading.Thread(
            target=self.command_loop,
            name="commands",
            daemon=True,
        )
        activation_thread = threading.Thread(
            target=self.external_activation_loop,
            name="external-activation",
            daemon=True,
        )

        stdin_thread.start()
        command_thread.start()
        activation_thread.start()

        try:
            self.poll_loop()
        finally:
            self.stop_event.set()
            self.command_event.set()
            self.poll_ipc.close()
            self.command_ipc.close()
            self.event_ipc.close()
            self.focus_verify_ipc.close()
            if self.live_header_transport is not None:
                self.live_header_transport.close()
            elif self.live_owner is not None:
                self.release_live_owner()
            if self.native_pair_key is not None:
                self.native_command("stage_director_social clear")
                self.native_pair_key = None
            self.native_pair_ipc.close()


class OwnerSession:
    """Explicit serial candidate lane on the existing helper executable.

    No normal poll, event or command threads. Expected window IDs are
    independently checked by native transaction admission and tree reads.
    Only an already-docked exact V1 slot can enter this candidate.
    """
    def __init__(self, bridge, *, ipc=None, transport_factory=None):
        if not bridge.owned_legacy_candidate:
            raise ValueError("Owner session requires candidate bridge")
        self.bridge = bridge
        self.ipc = ipc
        self.transport_factory = transport_factory
        self.transport = None
        self.key = None
        self.sequence = 0
        self.phase = "NEW"

    def dispatch(self, message):
        if not isinstance(message, dict) or message.get("op") != "headerOwner":
            return None
        operation, e = message.get("operation"), message.get("envelope")
        if not isinstance(operation, str) or not isinstance(e, dict):
            return None
        key = tuple(e.get(k) for k in ("epoch","requestId","hostId","guestId","rail","inset"))
        sequence = e.get("sequence")
        reply = dict(event="headerOwnerReply", operation=operation, ok=False,
                     **{k:e.get(k) for k in ("epoch","requestId","sequence")})
        if (any(type(v) is not int for v in key)
                or any(not 0 < v < 2**53 for v in key[:4])
                or key[2] == key[3] or not 40 <= key[4] <= 500 or not 0 <= key[5] <= 20
                or type(sequence) is not int or not self.sequence < sequence < 2**53
                or (self.key is not None and key != self.key)
                or self.phase in ("HOLD","FINISHED")):
            return reply
        self.sequence = sequence
        try:
            if operation == "establish" and self.phase == "NEW":
                b = self.bridge
                if not b.freeze_geometry_commands():
                    raise ValueError("geometry barrier unavailable")
                # Explicit candidate intent, not geometry evidence.
                b.discord_selected = b.discord_ready = b.discord_docked = True
                b.discord_kind = "main"
                b.app_selector_width, b.discord_inset = key[4:]
                ack = b.establish_owned_legacy(*key[:4], ipc=self.ipc)
                if ack is None:
                    raise ValueError("legacy admission refused")
                self.key = key
                self.phase = "READY"
                return dict(reply, ok=True, sample=self._sample(ack))
            if operation == "probe" and self.phase == "READY":
                legacy = self.bridge.take_owned_legacy()
                if legacy is None:
                    raise ValueError("legacy transfer refused")
                if self.transport_factory is None:
                    from SocialExternalHeaderTransport import OwnerTransport
                    self.transport_factory = OwnerTransport
                self.transport = self.transport_factory(legacy_owner=legacy)
                self.phase = "TRANSFERRED"
            if self.phase == "TRANSFERRED" and self.transport is not None:
                result = self.transport.dispatch(operation, e)
                if self.transport.phase == "CLOSED":
                    ack = self.bridge.accept_restored_legacy(self.transport)
                    if ack is None or not self.bridge.resume_geometry_commands():
                        raise ValueError("legacy return refused")
                    self.transport = None
                    self.phase = "RESTORED"
                    result["legacyReturned"] = True
                elif self.transport.phase == "HOLD" or result.get("ok") is not True:
                    self.phase = "HOLD"
                return dict(result, event="headerOwnerReply")
            if operation == "finish" and self.phase in ("READY","RESTORED"):
                tx = self.bridge.legacy_owner
                if tx is None or tx.receipt() is None or not tx.clear():
                    raise ValueError("candidate teardown refused")
                self.bridge.legacy_owner = None
                self.phase = "FINISHED"
                return dict(reply, ok=True)
            return reply
        except (ValueError, RuntimeError, OSError, ConnectionError, TypeError, KeyError):
            self.phase = "HOLD"
            return reply

    @staticmethod
    def _sample(ack):
        return dict(open=True, external=True, hostVisible=True, guestVisible=True,
                    hostShell="xdg_shell", guestShell="xdg_shell",
                    **{k:ack[k] for k in ("epoch","requestId","hostId","guestId",
                                          "rail","inset","host","guest")})

    def close(self):
        # No automatic mutation on EOF or uncertain process death.
        if self.transport is not None:
            self.transport.close()
        elif self.bridge.legacy_owner is not None:
            self.bridge.legacy_owner.ipc.close()


def run_owner_session(bridge) -> int:
    session = OwnerSession(bridge)
    try:
        for raw in sys.stdin:
            if len(raw) > 65536:
                return 2
            try:
                reply = session.dispatch(json.loads(raw))
            except (ValueError, TypeError):
                return 2
            if reply is None:
                return 2
            print(json.dumps(reply,separators=(",",":")),flush=True)
            if session.phase in ("HOLD","FINISHED"):
                return 0 if session.phase == "FINISHED" else 2
    finally:
        session.close()
    return 0 if session.phase in ("NEW","FINISHED") else 2


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--interval-ms",
        type=float,
        default=8.0,
        help="Geometry sample interval while watch mode is active.",
    )
    parser.add_argument("--owner-session", action="store_true",
                        help="Isolated already-docked owner protocol candidate.")
    parser.add_argument("--prefer-owned-legacy", action="store_true",
                        help="Negotiate owned V1 in the normal live helper.")
    args = parser.parse_args()

    if args.owner_session:
        if not (os.environ.get("SWAYSOCK") or os.environ.get("I3SOCK")):
            return 2
        return run_owner_session(Bridge(max(1.0, args.interval_ms) / 1000.0,
                                        owned_legacy_candidate=True))
    bridge = Bridge(max(1.0, args.interval_ms) / 1000.0,
                    prefer_owned_legacy=args.prefer_owned_legacy)

    try:
        bridge.run()
    except KeyboardInterrupt:
        pass
    except Exception as exc:
        print(
            f"fatal: {exc}",
            file=sys.stderr,
            flush=True,
        )
        return 1

    return 0


if __name__ == "__main__":
    raise SystemExit(main())

