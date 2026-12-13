#!/usr/bin/env python3
"""Give every pull-request workflow a superseded-run cancellation block.

PR runs group per workflow and PR number, so a new push cancels that PR's
older run. Every other event groups by its own run id: GitHub keeps only one
pending run per group, so a shared key such as github.ref would let a newer
queued main run replace an older one even without cancel-in-progress.

Idempotent and concurrency-only: a workflow that triggers on pull_request
or pull_request_target and has no top-level `concurrency:` gets BLOCK,
inserted after its `on:` block. Triggers, paths, jobs, runners and
permissions are never touched. Each edit is verified by parsing the file
before and after: the only allowed difference is the new key.

Usage: scripts/ci/add_pr_concurrency.py [--check] [workflow_dir]
  --check  change nothing; exit 1 if any file would change.
"""
import glob
import os
import re
import sys

import yaml

BLOCK = (
    "concurrency:\n"
    "  group: ${{ github.workflow }}-${{ github.event.pull_request.number || github.run_id }}\n"
    "  cancel-in-progress: ${{ github.event_name == 'pull_request' || github.event_name == 'pull_request_target' }}\n"
)
PR_EVENTS = {"pull_request", "pull_request_target"}
TOP_KEY = re.compile(r"^[A-Za-z_\"'][^:\n]*:")


def events(doc):
    # PyYAML reads the bare `on` key as True.
    on = doc.get(True, doc.get("on"))
    if isinstance(on, str):
        return {on}
    if isinstance(on, (list, dict)):
        return set(on)
    return set()


def insert(text):
    lines = text.splitlines(keepends=True)
    on_index = next(i for i, line in enumerate(lines) if re.match(r"^[\"']?on[\"']?\s*:", line))
    nxt = next(i for i in range(on_index + 1, len(lines)) if TOP_KEY.match(lines[i]))
    # Column-0 comments directly above the next key belong to that key.
    while nxt - 1 > on_index and lines[nxt - 1].startswith("#"):
        nxt -= 1
    blank_style = lines[nxt - 1].strip() == ""
    return "".join(lines[:nxt]) + BLOCK + ("\n" if blank_style else "") + "".join(lines[nxt:])


def main(argv):
    check = "--check" in argv
    args = [a for a in argv if a != "--check"]
    root = args[0] if args else ".github/workflows"
    files = sorted(glob.glob(os.path.join(root, "*.yml")) + glob.glob(os.path.join(root, "*.yaml")))
    report = {"total": len(files), "pr": 0, "added": [], "had": [], "skipped_non_pr": [], "unparseable": []}
    for path in files:
        with open(path, encoding="utf-8") as handle:
            text = handle.read()
        try:
            before = yaml.safe_load(text)
        except yaml.YAMLError:
            report["unparseable"].append(path)
            continue
        if not isinstance(before, dict) or not (events(before) & PR_EVENTS):
            report["skipped_non_pr"].append(path)
            continue
        report["pr"] += 1
        if "concurrency" in before:
            report["had"].append(path)
            continue
        updated = insert(text)
        after = yaml.safe_load(updated)
        expected = dict(before)
        expected["concurrency"] = yaml.safe_load(BLOCK)["concurrency"]
        if after != expected or updated.count(BLOCK) != 1:
            raise SystemExit("refusing unverifiable edit: " + path)
        report["added"].append(path)
        if not check:
            with open(path, "w", encoding="utf-8") as handle:
                handle.write(updated)
    def section(label, items):
        print("%-28s %d" % (label, len(items)))
        for item in items:
            print("    " + item)
    print("%-28s %d" % ("total workflows:", report["total"]))
    print("%-28s %d" % ("PR-triggered:", report["pr"]))
    print("%-28s %d" % ("newly given concurrency:" if not check else "would add concurrency:", len(report["added"])))
    section("already had concurrency:", report["had"])
    section("skipped, not PR-triggered:", report["skipped_non_pr"])
    section("skipped, unparseable YAML:", report["unparseable"])
    return 1 if check and report["added"] else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
