"""III.5d disposable SDK/Claude test: only the existing static synthetic note.

No live notebook, production broker, authentication, or graphical Grant action.
Only an explicit --claude invocation starts Claude. --smoke uses a local SDK client.
"""
import argparse
import asyncio
from contextlib import contextmanager
from datetime import timedelta
from importlib.metadata import version
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time
import unittest

HERE = Path(__file__).resolve()
ROOT = HERE.parents[3]
sys.path.insert(0, str(HERE.parent.parent))
from test_ai_permission_joined import B, C, E, P, RECORD, GENERATOR, scope_from_review

NAME = "post-apollo-scope-pilot"
SDK = "1.28.1"
SCHEMA = {"type": "object", "properties": {
    "note": {"type": "string", "enum": ["n1"]},
    "revision": {"type": "integer", "enum": [1]}},
    "required": ["note", "revision"], "additionalProperties": False}
QUERY = {"note": "n1", "revision": 1}


def clock_ns():
    return time.clock_gettime_ns(time.CLOCK_BOOTTIME)


def selected_review():
    """Choose all four fields and 120 s from the actual merged JS review policy."""
    result = subprocess.run(["node", str(GENERATOR)], cwd=ROOT, capture_output=True,
                            text=True, check=True, timeout=15)
    vectors = json.loads(result.stdout)["vectors"]
    choices = [v["review"] for v in vectors if v["seconds"] == 120 and v["mask"] == 15]
    if len(choices) != 1:
        raise ValueError("Unexpected review vectors")
    scope, seconds = scope_from_review(choices[0])
    if scope.fields != P.FIELDS or seconds != 120:
        raise ValueError("Unexpected review scope")
    return choices[0]


class Refused(Exception):
    pass


class Gate:
    """Single-process fixture state, with an exclusive local launch claim.

    The marker prevents an ordinary SDK worker restart from resetting the
    experiment. It is not protected against a hostile same-UID process.
    """
    def __init__(self, review, control, start, clock=clock_ns):
        self.scope, seconds = scope_from_review(review)
        self.control = Path(control)
        self.start = start
        self.clock = clock
        if type(start) is not int or start < 0 or not self.control.is_dir():
            raise Refused()
        if not 0 <= self.now() < seconds * 1000:
            raise Refused()
        if (self.control / "revoked").exists():
            raise Refused()
        try:
            fd = os.open(self.control / "claimed", os.O_WRONLY | os.O_CREAT
                         | os.O_EXCL | os.O_NOFOLLOW, 0o600)
            os.close(fd)
        except OSError:
            raise Refused() from None
        self.attempt = E.advance(E.begin(B, 0, 200_000), 0,
                                 E.Event(B, 1, "FIXTURE_PROOF_ACCEPTED"))
        self.grant = P.issue("fixture-wire-grant", self.attempt, self.scope,
                             0, seconds * 1000)

    def now(self):
        return (self.clock() - self.start) // 1_000_000

    def local_closed(self):
        return (not (self.control / "claimed").is_file()
                or (self.control / "revoked").exists())

    def refresh(self):
        if self.local_closed():
            self.grant = P.revoke(self.grant)
        self.grant = P._check(self.grant, self.attempt, self.now())
        return self.grant.state

    def ready(self):
        return self.refresh() == "READY"

    def read(self, name, arguments):
        if not self.ready():
            raise Refused()
        if (name != "notes_read" or type(arguments) is not dict
                or set(arguments) != {"note", "revision"}
                or type(arguments["note"]) is not str
                or type(arguments["revision"]) is not int
                or arguments != QUERY):
            self.grant = P.revoke(self.grant)
            raise Refused()
        self.grant = P.reserve(self.grant, self.attempt, self.scope, self.now())
        if self.refresh() != "RESERVED":
            raise Refused()
        self.grant = P.acquire(self.grant, self.attempt, self.now())
        if self.refresh() != "STAGED":
            raise Refused()
        self.grant, data = P.release(self.grant, self.attempt, self.scope, self.now())
        if data is None or self.local_closed():
            raise Refused()
        return data

    def close(self):
        self.grant = P.revoke(self.grant)


def check_sdk():
    if version("mcp") != SDK:
        raise RuntimeError("Required existing MCP SDK " + SDK)


async def serve(gate):
    from mcp import types
    from mcp.server import Server
    from mcp.server.stdio import stdio_server
    server = Server(NAME)

    @server.list_tools()
    async def list_tools():
        if not gate.ready():
            return []
        return [types.Tool(name="notes_read",
                           description="Read one static synthetic note; no live Notes access.",
                           inputSchema=SCHEMA,
                           annotations=types.ToolAnnotations(readOnlyHint=True,
                                                             destructiveHint=False,
                                                             openWorldHint=False))]

    @server.call_tool(validate_input=False)
    async def call_tool(name, arguments):
        try:
            data = gate.read(name, arguments)
        except Refused:
            return types.CallToolResult(isError=True, content=[
                types.TextContent(type="text", text="Synthetic session request refused")])
        return types.CallToolResult(isError=False, content=[
            types.TextContent(type="text", text=json.dumps(data, ensure_ascii=False))])

    try:
        async with stdio_server() as (read, write):
            await server.run(read, write, server.create_initialization_options())
    finally:
        gate.close()


@contextmanager
def session(review):
    """Fresh disposable attempt; no control files in the notebook or repository."""
    scope_from_review(review)
    with tempfile.TemporaryDirectory(prefix="pa-ai-scope-") as tmp:
        root = Path(tmp).resolve()
        control = root / "control"
        workspace = root / "empty-workspace"
        control.mkdir(mode=0o700)
        workspace.mkdir(mode=0o700)
        args = ["-I", "-B", str(HERE), "--worker", str(control),
                str(clock_ns()), json.dumps(review, separators=(",", ":"))]
        try:
            yield control, workspace, args
        finally:
            (control / "revoked").touch(mode=0o600, exist_ok=True)


async def smoke(review):
    from mcp import ClientSession, StdioServerParameters
    from mcp.client.stdio import stdio_client
    # Each scenario is a distinct explicit local synthetic attempt.
    for scenario in ("read", "wrong-note", "wrong-revision", "extra", "revoke"):
        with session(review) as (control, workspace, args):
            params = StdioServerParameters(command=sys.executable, args=args, cwd=str(workspace))
            async with stdio_client(params) as (read, write):
                async with ClientSession(read, write,
                                         read_timeout_seconds=timedelta(seconds=10)) as client:
                    info = await client.initialize()
                    assert info.serverInfo.name == NAME
                    tools = (await client.list_tools()).tools
                    assert len(tools) == 1 and tools[0].name == "notes_read"
                    assert tools[0].inputSchema == SCHEMA
                    query = dict(QUERY)
                    if scenario == "wrong-note":
                        query["note"] = "n2"
                    elif scenario == "wrong-revision":
                        query["revision"] = 2
                    elif scenario == "extra":
                        query["grant"] = "override"
                    elif scenario == "revoke":
                        (control / "revoked").touch(mode=0o600)
                    result = await client.call_tool("notes_read", query)
                    if scenario == "read":
                        assert not result.isError
                        assert json.loads(result.content[0].text) == RECORD
                    else:
                        assert result.isError
                    assert (await client.call_tool("notes_read", QUERY)).isError
                    assert not (await client.list_tools()).tools
                    print("PASS SDK", scenario, "// repeat refused / discovery closed", flush=True)
    print("III.5d SYNTHETIC SDK WIRE PASS")


def launch_claude(review):
    claude = shutil.which("claude")
    if not claude:
        raise RuntimeError("Existing Claude Code executable not found")
    with session(review) as (_, workspace, args):
        config = json.dumps({"mcpServers": {NAME: {
            "type": "stdio", "command": sys.executable, "args": args}}})
        command = [claude, "--strict-mcp-config", "--mcp-config", config,
                   "--tools", "", "--permission-mode", "default", "--settings",
                   '{"disableAllHooks":true,"disableClaudeAiConnectors":true}']
        env = {**os.environ, "ENABLE_TOOL_SEARCH": "false",
               "ENABLE_CLAUDEAI_MCP_SERVERS": "false"}
        print("SYNTHETIC ONLY: n1 revision 1, all four fields, one retrieval, "
              "120 seconds from launch. Check /mcp; no automatic prompt.", flush=True)
        return subprocess.call(command, cwd=workspace, env=env)


class LocalTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.review = selected_review()

    @contextmanager
    def gate(self):
        with tempfile.TemporaryDirectory(prefix="pa-ai-scope-test-") as tmp:
            tick = [0]
            gate = Gate(self.review, Path(tmp), 0, lambda: tick[0] * 1_000_000)
            yield gate, tick, Path(tmp)

    def test_exact_read_and_spend(self):
        with self.gate() as (g, _, root):
            self.assertTrue(g.ready())
            self.assertEqual(g.read("notes_read", QUERY), RECORD)
            self.assertFalse(g.ready())
            with self.assertRaises(Refused):
                g.read("notes_read", QUERY)
            with self.assertRaises(Refused):
                Gate(self.review, root, 0, lambda: 0)

    def test_scope_refusals(self):
        for name, args in (("notes_write", QUERY), ("notes_read", {"note": "n2", "revision": 1}),
                           ("notes_read", {"note": "n1", "revision": True}),
                           ("notes_read", {**QUERY, "grant": True})):
            with self.gate() as (g, _, _root):
                with self.assertRaises(Refused):
                    g.read(name, args)
                self.assertFalse(g.ready())

    def test_expiry_revoke_and_marker_loss(self):
        for mode in ("expiry", "revoke", "marker-loss"):
            with self.gate() as (g, tick, root):
                if mode == "expiry":
                    tick[0] = 120_000
                elif mode == "revoke":
                    (root / "revoked").touch()
                else:
                    (root / "claimed").unlink()
                with self.assertRaises(Refused):
                    g.read("notes_read", QUERY)
                self.assertFalse(g.ready())

    def test_candidate_still_closed(self):
        wire = json.dumps({"contract": C.CONTRACT, "capability": "notes.read",
                           "arguments": QUERY}).encode()
        self.assertFalse(C.decide(wire)["allowed"])
        self.assertFalse(P.decision(None, QUERY)["allowed"])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--self-test", action="store_true")
    group.add_argument("--smoke", action="store_true")
    group.add_argument("--claude", action="store_true")
    group.add_argument("--worker", nargs=3, metavar=("CONTROL", "START_NS", "REVIEW"))
    options = parser.parse_args()
    if options.self_test:
        suite = unittest.defaultTestLoader.loadTestsFromTestCase(LocalTests)
        return 0 if unittest.TextTestRunner(verbosity=2).run(suite).wasSuccessful() else 1
    check_sdk()
    if options.worker:
        control, start, review = options.worker
        gate = Gate(json.loads(review), control, int(start))
        asyncio.run(serve(gate))
    else:
        review = selected_review()
        if options.smoke:
            asyncio.run(asyncio.wait_for(smoke(review), 90))
        else:
            return launch_claude(review)
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, RuntimeError, Refused) as exc:
        print("Synthetic pilot stopped:", type(exc).__name__, file=sys.stderr)
        sys.exit(1)
