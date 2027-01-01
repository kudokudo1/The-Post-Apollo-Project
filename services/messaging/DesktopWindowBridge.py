#!/usr/bin/env python3
"""Fail-closed, opt-in Sway docking of an already-open provider desktop window.

Works on the provider's *window*, not its messages, session, or credentials.
Only a uniquely matched real provider process can be docked. A generated Sway
con_id is used so no regex or broad app_id/class selector can affect others.
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import subprocess
import time

EXECUTABLE_NAMES = {
    "signal": frozenset({"signal-desktop", "signal-desktop.AppImage"}),
    "viber": frozenset({"viber", "Viber"}),
    "wechat": frozenset({"wechat", "weixin", "WeChat", "Weixin"}),
}
MARK_PREFIX = "post-apollo-social-desktop-"
SELECTOR_WIDTH = 110
MAX_TREE_SIZE = 8 * 1024 * 1024


def walk(tree):
    if not isinstance(tree, dict):
        return
    yield tree
    for key in ("nodes", "floating_nodes"):
        for child in tree.get(key, []) or []:
            yield from walk(child)


def executable_name(pid: int) -> str:
    if not isinstance(pid, int) or isinstance(pid, bool) or pid <= 0:
        return ""
    try:
        return Path(os.readlink(f"/proc/{pid}/exe")).name
    except (OSError, ValueError):
        return ""


def candidates(tree: dict, service: str, name_reader=executable_name) -> list[dict]:
    if service not in EXECUTABLE_NAMES:
        raise ValueError("Unsupported service")
    found = []
    for node in walk(tree):
        cid = node.get("id")
        pid = node.get("pid")
        if not isinstance(cid, int) or isinstance(cid, bool) or cid <= 0:
            continue
        if not isinstance(pid, int) or isinstance(pid, bool) or pid <= 0:
            continue
        # Must be a real client view. Do not mistake Sway workspaces/containers
        # or unrelated processes for the messaging application.
        view_id = node.get("app_id") or (node.get("window_properties") or {}).get("class")
        if not isinstance(view_id, str) or not view_id:
            continue
        if name_reader(pid) in EXECUTABLE_NAMES[service]:
            found.append(node)
    return found


def unique_window(tree: dict, service: str, name_reader=executable_name) -> dict | None:
    found = candidates(tree, service, name_reader)
    # No arbitrary largest-window choice; two matching windows is ambiguous.
    return found[0] if len(found) == 1 else None


def social_window(tree: dict) -> dict | None:
    matches = [
        node for node in walk(tree)
        if node.get("name") == "QS_SOCIAL_MENU"
        and isinstance(node.get("rect"), dict)
        and node.get("visible") is True
    ]
    return matches[0] if len(matches) == 1 else None


def read_tree() -> dict:
    result = subprocess.run(
        ["swaymsg", "-r", "-t", "get_tree"], text=True, capture_output=True,
        timeout=4, check=True,
    )
    if len(result.stdout) > MAX_TREE_SIZE:
        raise ValueError("Sway window tree is too large")
    tree = json.loads(result.stdout)
    if not isinstance(tree, dict):
        raise ValueError("Unexpected Sway tree")
    return tree


def dock_rect(social: dict, header_reserve: int = 0) -> tuple[int, int, int, int]:
    if type(header_reserve) is not int or header_reserve not in (0,56):
        raise ValueError("Unsupported header reservation")
    rect = social["rect"]
    width, height = int(rect["width"]), int(rect["height"])
    if width < SELECTOR_WIDTH + 230 or height < 220 + header_reserve:
        raise ValueError("Social menu is too small to dock a provider")
    x = int(rect["x"]) + SELECTOR_WIDTH + 1
    y = int(rect["y"]) + 1 + header_reserve
    return x, y, width - SELECTOR_WIDTH - 2, height - 2 - header_reserve


def observed_marked_actor(tree, service, con_id, pid, *, name_reader=executable_name):
    """Read only the explicitly marked, exact provider actor; never discover
    a new candidate or grant authority from a mark alone."""
    if service not in EXECUTABLE_NAMES or type(con_id) is not int or con_id<=0 or type(pid) is not int or pid<=0:
        return None
    mark=MARK_PREFIX+service
    marked=[n for n in walk(tree) if mark in (n.get("marks") or [])]
    if len(marked)!=1:
        return None
    n=marked[0]
    if (n.get("id")!=con_id or n.get("pid")!=pid or n.get("visible") is not True
            or n.get("shell") not in ("xdg_shell","xwayland")
            or name_reader(pid) not in EXECUTABLE_NAMES[service]):
        return None
    rect=n.get("rect")
    if not isinstance(rect,dict) or any(type(rect.get(k)) is not int for k in ("x","y","width","height")) or min(rect["width"],rect["height"])<=0:
        return None
    return dict(serviceId=service,conId=con_id,pid=pid,shell=n["shell"],visible=True,
                focused=n.get("focused") is True,rect={k:rect[k] for k in ("x","y","width","height")})


def sway_command(text: str) -> None:
    response = subprocess.run(["swaymsg", "-r", text],
                              text=True, capture_output=True, timeout=4,
                              check=True)
    data = json.loads(response.stdout)
    if not isinstance(data, list) or not data or not all(
        isinstance(row, dict) and row.get("success") is True for row in data
    ):
        raise ValueError("Sway rejected the window operation")


def operation(action: str, service: str, *, tree: dict | None = None,
              name_reader=executable_name, execute=sway_command,
              header_reserve=0, readback=None) -> dict:
    if service not in EXECUTABLE_NAMES or action not in ("probe", "dock", "hide"):
        raise ValueError("Unsupported provider-window action")
    if type(header_reserve) is not int or header_reserve not in (0,56):
        raise ValueError("Unsupported header reservation")
    if tree is None:
        readback=readback or read_tree
        tree=read_tree()
    if action=="dock" and header_reserve and readback is None:
        raise ValueError("A reserved dock requires independent geometry readback")
    matches = candidates(tree, service, name_reader)
    window = matches[0] if len(matches) == 1 else None
    mark = MARK_PREFIX + service
    managed = window is not None and mark in (window.get("marks") or [])
    result = {
        "serviceId": service, "action": action,
        "windowAvailable": window is not None,
        "ambiguous": len(matches) > 1, "docked": bool(managed),
        "changed": False,
    }
    if action == "probe":
        result["detail"] = (
            "Multiple provider windows detected; cannot dock safely" if len(matches) > 1
            else "Provider window available for docking" if window
            else "No uniquely identified provider window; leave it separate"
        )
        return result
    if window is None:
        result["detail"] = "Provider window not uniquely identified; nothing changed"
        return result
    cid = int(window["id"])
    criterion = f"[con_id={cid}]"
    if action == "hide":
        if not managed or not window.get("visible",False):
            result["detail"] = "Window is not managed by Social; nothing changed"
            return result
        execute(f"{criterion} move scratchpad")
        result["changed"] = True
        result["detail"] = "Managed provider window hidden"
        return result

    social = social_window(tree)
    if social is None:
        result["detail"] = "Post-Apollo Social window not visible; nothing changed"
        return result
    if header_reserve and (social.get("shell")!="xdg_shell" or type(social.get("id")) is not int or social["id"]<=0):
        result["detail"]="Exact Social backing not verified; nothing changed"
        return result
    x, y, width, height = dock_rect(social,header_reserve)
    # No provider account data is read, and neither 'kill' nor package setup
    # is ever issued. A mark allows hide to affect only windows we docked.
    commands = [f"{criterion} floating enable",
                f"{criterion} border none"]
    if managed and not window.get("visible", False):
        commands.append(f"{criterion} scratchpad show")
    commands += [
        f"{criterion} resize set width {width} px height {height} px",
        f"{criterion} move absolute position {x} px {y} px",
        f"{criterion} mark --add {mark}",
        f"{criterion} focus",
    ]
    execute("; ".join(commands))
    result["changed"] = True
    if header_reserve:
        desired=dict(x=x,y=y,width=width,height=height)
        # Bounded read-only settle after the one explicit dock mutation.
        # The marked actor, actual host and exact slot must all agree.
        deadline=time.monotonic()+.6
        while True:
            fresh=readback()
            h=social_window(fresh)
            g=observed_marked_actor(fresh,service,cid,window["pid"],name_reader=name_reader)
            if h and h.get("id")==social.get("id") and h.get("rect")==social.get("rect") and g and g["rect"]==desired:
                result["receipt"]=dict(conId=cid,pid=window["pid"],hostId=h["id"],headerReserve=header_reserve,rect=desired)
                break
            if time.monotonic()>=deadline:
                result["docked"]=False
                result["detail"]="Provider dock not verified; external header not admitted"
                return result
            time.sleep(.02)
    result["docked"] = True
    result["detail"] = "Provider desktop window docked; native chat API still unsupported"
    return result


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description="Explicit Post-Apollo desktop window docking")
    parser.add_argument("action", choices=("probe", "dock", "hide"))
    parser.add_argument("service", choices=tuple(EXECUTABLE_NAMES))
    parser.add_argument("--header-reserve",type=int,choices=(0,56),default=0)
    args = parser.parse_args(argv)
    try:
        print(json.dumps(operation(args.action, args.service, header_reserve=args.header_reserve), separators=(",", ":")))
        return 0
    except (ValueError, OSError, subprocess.CalledProcessError, subprocess.TimeoutExpired,
            json.JSONDecodeError, OverflowError):
        # Never echo arbitrary Sway window titles or environment/session data.
        print(json.dumps({
            "serviceId": args.service, "action": args.action,
            "windowAvailable": False, "docked": False, "changed": False,
            "detail": "Provider window action unavailable; no safe match confirmed",
        }))
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
