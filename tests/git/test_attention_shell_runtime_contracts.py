#!/usr/bin/env python3
"""Execute the actual Attention shell builder against a fake GitHub CLI.

A static substring check missed a doubled-backslash newline that made the
entire generated Bash script a malformed single line.
"""
import json
import os
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
provider = (ROOT / "services/github/GitHubAttentionProvider.qml").read_text()
start = provider.index(
    "        const args = GitHubBatch.wrap("
    if "        const args = GitHubBatch.wrap(" in provider
    else "        const args = [",
    provider.index("    function refresh(values)")
)
end = provider.index("        refreshProcess.exec(args);", start)
js_body = provider[start:end] + "\n        return args;\n"
# Evaluate the real imported batch helper in an isolated Node VM rather than
# replacing it with a fake. This retains the existing generated Bash test.
batch_helper = ROOT / "services/github/GitHubToolboxBatch.js"
node = (
    "const fs=require('fs'); const vm=require('vm');\n"
    + "const GitHubBatch={};\n"
    + "vm.runInNewContext(fs.readFileSync("
    + json.dumps(str(batch_helper))
    + ", 'utf8').replace(/^\\.pragma library\\s*/, ''), GitHubBatch);\n"
    + "const fn = new Function('targets', 'maxPullRequestsPerRepository', 'GitHubBatch', "
    + json.dumps(js_body) + ");\n"
    + "process.stdout.write(JSON.stringify(fn(['kudokudo1/fixture'], 10, GitHubBatch)));\n"
)
built = subprocess.run(["node", "-e", node], capture_output=True, text=True, check=True)
args = json.loads(built.stdout)
assert args[:2] == ["bash", "-lc"], args[:2]
assert args[3] == "pa-github-attention"
assert args[6] == "kudokudo1/fixture"
script = args[4]
# The outer runner and the original evidence-producing inner script must both
# be valid Bash. No real Toolbox is run by the fixture's plain fake gh.
subprocess.run(["bash", "-n", "-c", args[2]], check=True,
               capture_output=True, text=True)
assert "\nfor repo in \"$@\"; do\n" in script, "shell commands must be separated by actual newlines"
subprocess.run(["bash", "-n", "-c", script], check=True, capture_output=True, text=True)

fixture = {
    "data": {"repository": {"pullRequests": {"nodes": [{
        "number": 7,
        "title": "Fixture PR",
        "state": "OPEN",
        "url": "https://github.com/kudokudo1/fixture/pull/7",
        "isDraft": False,
        "updatedAt": "2026-10-16T08:00:00Z",
        "author": {"login": "fixture-author"},
        "headRefName": "fix/fixture",
        "baseRefName": "main",
        "headRefOid": "abcdef123456",
        "reviewDecision": "",
        "mergeStateStatus": "CLEAN",
        "mergeable": "MERGEABLE",
        "reviewRequests": {"totalCount": 0, "nodes": []},
        "commits": {"nodes": [{"commit": {"statusCheckRollup": {
            "state": "SUCCESS", "contexts": {"nodes": [{
                "__typename": "CheckRun", "name": "fixture-ci",
                "status": "COMPLETED", "conclusion": "SUCCESS"
            }]}
        }}}]}
    }]}}}
}
with tempfile.TemporaryDirectory(prefix="attention-shell-test-") as temp:
    gh = Path(temp) / "gh"
    gh.write_text(
        "#!/bin/sh\n"
        "if [ \"$1\" = api ] && [ \"$2\" = user ]; then printf 'fixture-viewer\\n'; exit 0; fi\n"
        "if [ \"$1\" = api ] && [ \"$2\" = graphql ]; then printf '%s\\n' \"$FAKE_GRAPHQL\"; exit 0; fi\n"
        "printf 'unexpected gh invocation: %s\\n' \"$*\" >&2\nexit 30\n"
    )
    gh.chmod(0o755)
    # Execute the exact generated inner/outer scripts without login startup
    # replacing the fixture PATH with the operator's real gh. No inherited
    # credentials, gh config, or home; exact argv/line boundaries checked above.
    env = {"PATH":temp + os.pathsep + "/usr/bin", "HOME":temp,
           "GH_CONFIG_DIR":temp, "FAKE_GRAPHQL":json.dumps(fixture), "LANG":"C"}
    command = ["/bin/bash", "-c", *args[2:]]
    result = subprocess.run(command, env=env, capture_output=True, text=True, timeout=25)
    assert result.returncode == 0, (result.returncode, result.stderr, result.stdout)
    parsed = json.loads(result.stdout)
    assert parsed["viewerLogin"] == "fixture-viewer", parsed
    assert len(parsed["pullRequests"]) == 1, parsed
    assert parsed["pullRequests"][0]["number"] == 7, parsed
    assert parsed["repositories"][0]["state"] == "OK", parsed
    env["FAKE_GRAPHQL"]='{"data":{"repository":null}}'
    failed = subprocess.run(command, env=env, capture_output=True, text=True, timeout=25, check=True)
    parsed = json.loads(failed.stdout)
    assert parsed["pullRequests"] == [] and parsed["repositories"][0]["state"] == "ERROR", parsed

print("ATTENTION GENERATED BASH // SYNTAX + FAKE GITHUB DATA PASS")
