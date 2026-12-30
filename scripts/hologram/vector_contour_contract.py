"""Bounded imported vector geometry, not SVG, QML, URLs or executable code."""
import re

GRID = 1_000_000
MAX_COMMANDS = 128
MAX_TOTAL_COMMANDS = 256
ARITY = {"M": 2, "L": 2, "Q": 4, "C": 6, "A": 6, "Z": 0}


def validate(v):
    if type(v) is not dict or set(v) != {"version", "commands", "fillRule", "color",
                                           "opacity", "sourceSha256", "sourcePart"}:
        return False
    if (type(v["version"]) is not int or v["version"] != 1
            or v["fillRule"] not in ("evenodd", "nonzero")
            or type(v["color"]) is not str or not re.fullmatch(r"#[0-9A-Fa-f]{6}", v["color"])
            or type(v["opacity"]) is not int or not 1 <= v["opacity"] <= 1000
            or type(v["sourceSha256"]) is not str or not re.fullmatch(r"[0-9a-f]{64}", v["sourceSha256"])
            or type(v["sourcePart"]) is not int or not 1 <= v["sourcePart"] <= 6):
        return False
    commands = v["commands"]
    if type(commands) is not list or not 3 <= len(commands) <= MAX_COMMANDS:
        return False
    opened = False
    draws = 0
    for row in commands:
        if type(row) is not list or not row or type(row[0]) is not str or row[0] not in ARITY:
            return False
        op, args = row[0], row[1:]
        if len(args) != ARITY[op] or not all(type(n) is int and 0 <= n <= GRID for n in args):
            return False
        if op == "M":
            if opened:
                return False
            opened, draws = True, 0
        elif op == "Z":
            if not opened or not draws:
                return False
            opened = False
        else:
            if not opened:
                return False
            if op == "A" and (args[0] == 0 or args[1] == 0
                              or args[2] not in (0, 1) or args[3] not in (0, 1)):
                return False
            draws += 1
    return not opened
