"""Bounded startup observation language. Times are from the first QML marker,
not CPU time, per-widget construction duration, or launch elapsed time."""
import re

EAGER = {
    "appcontrol-host": "App Control host", "media": "Hi-Fi/media dock",
    "camera": "Camera", "hospital": "Hospital", "finance-host": "Finance host",
    "git-host": "Git host", "company-network": "Company", "tasks": "TASKS",
    "forest": "Forest", "apollo-hub": "Apollo Hub", "network": "Network",
    "cpuplus": "Apollo Console", "weather": "Weather", "volume": "Volume dock",
    "social": "Social", "time": "Time Machine", "notifications": "Notifications",
    "trash": "Trash", "tomograph": "Tomograph", "projector": "Projector",
    "creation-station": "Creation Station", "music-creation-station": "Music Creation Station",
    "soul": "Apollo Engine", "cherry": "Cherry", "credenza": "Credenza", "power": "Power",
}
PHASE = {"shell-completed": "Shell completion callback", "event-loop": "First event-loop turn",
         "top-assigned": "Top output assigned", "top-mapped": "Top mapped",
         "top-frame": "Top frame submitted", "dock-assigned": "Dock output assigned",
         "dock-mapped": "Dock mapped", "dock-frame": "Dock frame submitted",
         "rails-ready": "Both rails verified", "finance-prewarm": "Finance explicit prewarm mounted",
         "git-prewarm": "Git explicit prewarm mounted"}
LABELS = {**EAGER, **PHASE}
MAX_MS = 600_000
MAX_PAYLOAD = 2048


def valid(items, max_ms=MAX_MS):
    if not isinstance(items, list) or not 0 < len(items) <= len(LABELS):
        return False
    seen = set()
    prior = 0
    for item in items:
        if not isinstance(item, dict) or set(item) != {"id", "elapsedMs"}:
            return False
        key, stamp = item["id"], item["elapsedMs"]
        if not isinstance(key, str) or key not in LABELS or key in seen:
            return False
        if type(stamp) is not int or not prior <= stamp <= min(max_ms, MAX_MS):
            return False
        seen.add(key)
        prior = stamp
    return items[0]["elapsedMs"] == 0


def decode(token):
    if not token.startswith("m=") or len(token) > MAX_PAYLOAD:
        return None
    rows = []
    for field in token[2:].split(","):
        match = re.fullmatch(r"([a-z-]{1,28}):(0|[1-9][0-9]{0,5})", field)
        if not match:
            return None
        key, stamp = match.groups()
        rows.append({"id": key, "elapsedMs": int(stamp)})
    return rows if valid(rows) else None


def summary(items):
    if not items:
        return ""
    count = sum(row["id"] in EAGER for row in items)
    last = items[-1]
    # Count observed owner callbacks; never present them as equal work units.
    return f"CALLBACKS {count}/{len(EAGER)}  //  {LABELS[last['id']]} +{last['elapsedMs']/1000:.2f}s"
