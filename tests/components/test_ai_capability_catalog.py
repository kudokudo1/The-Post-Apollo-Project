"""Offline III.2 contract tests. No host storage, credentials or real providers."""
import importlib.util
import json
from pathlib import Path
import unittest
from unittest.mock import patch

SOURCE = Path(__file__).resolve().parents[2] / "services/connections/ai_capability_catalog.py"
spec = importlib.util.spec_from_file_location("ai_catalog", SOURCE)
catalog = importlib.util.module_from_spec(spec)
spec.loader.exec_module(catalog)


def frame(op, args, **extra):
    return json.dumps({"contract": catalog.CONTRACT, "capability": op,
                       "arguments": args, **extra}).encode("utf-8")


VALID = (
    ("knowledge.list", {}),
    ("knowledge.search", {"query": "lantern"}),
    ("knowledge.read", {"document": "Fixture/AGENTS.md"}),
    ("notes.list", {}),
    ("notes.search", {"query": "#pilot"}),
    ("notes.read", {"note": "n1", "revision": 1}),
)
DENIED = {"contract": catalog.CONTRACT, "allowed": False, "status": "REFUSED"}


class CatalogTests(unittest.TestCase):
    def test_catalog(self):
        rows = catalog.catalog()
        self.assertEqual([r["capability"] for r in rows], [op for op, _ in VALID])
        self.assertEqual(len({r["wireName"] for r in rows}), 6)
        for row, (op, args) in zip(rows, VALID):
            self.assertEqual(row["wireName"], op.replace(".", "_"))
            self.assertEqual(set(row["requiredArguments"]), set(args))
            self.assertEqual(row["owner"], op.split(".")[0])
            self.assertIs(row["enabled"], False)
            self.assertIs(row["readOnly"], True)
            self.assertEqual(row["state"], "HOLD")
        rows[0]["enabled"] = True
        rows[1]["requiredArguments"].clear()
        self.assertFalse(catalog.catalog()[0]["enabled"])
        self.assertEqual(catalog.catalog()[1]["requiredArguments"], ["query"])

    def test_valid_shape_is_still_denied(self):
        for op, args in VALID:
            with self.subTest(op=op):
                raw = frame(op, args)
                self.assertEqual(catalog.inspect_request(raw), "VALID_SHAPE")
                self.assertEqual(catalog.decide(raw), DENIED)
        returned = catalog.decide(frame("notes.list", {}))
        returned["allowed"] = True
        self.assertEqual(catalog.decide(frame("notes.list", {})), DENIED)

    def test_closed_schema(self):
        cases = [
            frame("notes.list", {}, principalId="claimed"),
            frame("notes.list", {}, grantId="claimed"),
            frame("notes.list", {}, sessionId="claimed"),
            frame("notes.list", {}, connectionId="claimed"),
            frame("notes.list", {}, policyEpoch=1),
            frame("notes.list", {}, purposeId="claimed"),
            frame("notes.list", {}, audience="claimed"),
            frame("notes.list", {"scope": "all"}),
            frame("notes.list", {"root": "/tmp"}),
            frame("knowledge.read", {"document": "Fixture/AGENTS.md", "path": "/tmp"}),
            frame("notes.read", {"note": "n1"}),
            frame("notes.read", {"note": "n1", "revision": 1, "fields": ["body"]}),
            frame("notes.list", []),
            frame("notes.list", None),
            frame("notes.list", {}, contract="other"),
            b'{"contract":"pa.ai-capability.v0","capability":"notes.list","arguments":{},"arguments":{}}',
            b'{"contract":"pa.ai-capability.v0","capability":"notes.search","arguments":{"query":"x","query":"y"}}',
        ]
        for raw in cases:
            with self.subTest(raw=raw):
                self.assertNotEqual(catalog.inspect_request(raw), "VALID_SHAPE")
                self.assertEqual(catalog.decide(raw), DENIED)

    def test_unknown_effects(self):
        for op in ("notes.write", "notes.delete", "knowledge.build", "attachment.read",
                   "shell.exec", "credential.read", "remote.connect", "notes_read",
                   "constructor", "__proto__", ""):
            raw = frame(op, {})
            self.assertEqual(catalog.inspect_request(raw), "UNKNOWN_CAPABILITY")
            self.assertEqual(catalog.decide(raw), DENIED)

    def test_argument_bounds(self):
        for op, field, values in (
            ("knowledge.search", "query", ["", " ", "x"*121, "😀"*61, "\x00", "\ud800", 2]),
            ("notes.search", "query", ["", "x"*161, "😀"*81, "\n", None]),
            ("knowledge.read", "document", ["/etc/passwd", "Fixture/../x.md",
                "Fixture//x.md", "Fixture/.hidden.md", "https://example.test/a.md",
                "Fixture\\x.md", "Fixture/x.svg", "Fixture/x.md%00", "x.md"]),
            ("notes.read", "note", ["n0", "n01", "n1000000001", "../n1", "n1\n", 1]),
            ("notes.read", "revision", [True, False, 0, -1, 1.0, "1", 1000000001]),
        ):
            for value in values:
                args = {"note": "n1", "revision": 1} if op == "notes.read" else {}
                args[field] = value
                raw = frame(op, args)
                with self.subTest(op=op, value=repr(value)):
                    self.assertEqual(catalog.inspect_request(raw), "INVALID_ARGUMENT")
                    self.assertEqual(catalog.decide(raw), DENIED)
        for op, args in (("knowledge.search", {"query": "x"*120}),
                         ("notes.search", {"query": "😀"*80}),
                         ("notes.read", {"note": "n1000000000", "revision": 1000000000})):
            self.assertEqual(catalog.inspect_request(frame(op, args)), "VALID_SHAPE")

    def test_frames(self):
        for raw in (None, {}, "", bytearray(b"{}"), b"", b"\xff", b"{}"*4096,
                    b"["*1800+b"]"*1800, b'{"n":NaN}', b'{"n":Infinity}',
                    b'{"n":-Infinity}', b"{} trailing"):
            self.assertEqual(catalog.inspect_request(raw), "INVALID_FRAME")
            self.assertEqual(catalog.decide(raw), DENIED)
        for raw in (b"null", b"[]", b"{}", b"1"):
            self.assertEqual(catalog.inspect_request(raw), "INVALID_SHAPE")
            self.assertEqual(catalog.decide(raw), DENIED)

    def test_nesting_is_explicit_and_string_aware(self):
        self.assertEqual(catalog.MAX_NESTING, 8)
        for depth in (8, 9, 1800):
            for left, right in ((b"[", b"]"), (b'{"x":', b"}")):
                if depth == 1800 and left != b"[":
                    continue  # exercise nesting independently of the frame byte bound
                raw = left * depth + b"0" + right * depth
                with self.subTest(depth=depth, left=left):
                    self.assertEqual(catalog.inspect_request(raw),
                                     "INVALID_SHAPE" if depth == 8 else "INVALID_FRAME")
                    self.assertEqual(catalog.decide(raw), DENIED)
        for query in ("[" * 20, "}" * 20, '"' + "[" * 20,
                      '\\' + '"' + "{" * 20, "\\\\" + "}" * 20):
            raw = frame("notes.search", {"query": query})
            self.assertEqual(catalog.inspect_request(raw), "VALID_SHAPE")
            self.assertEqual(catalog.decide(raw), DENIED)
        for raw in (b"]", b"{]", b'{"x":"unterminated}', b'{"x":['):
            self.assertEqual(catalog.inspect_request(raw), "INVALID_FRAME")
            self.assertEqual(catalog.decide(raw), DENIED)

    def test_no_owner_io(self):
        # Preload source and standard imports before guarding module execution.
        # This tests application I/O, not Python's normal module-loading reads.
        code = compile(SOURCE.read_bytes(), str(SOURCE), "exec")
        with patch("builtins.open", side_effect=AssertionError("file access")), \
             patch("os.open", side_effect=AssertionError("file access")), \
             patch("socket.socket", side_effect=AssertionError("network access")), \
             patch("subprocess.Popen", side_effect=AssertionError("process launch")):
            namespace = {}
            exec(code, namespace)
            self.assertEqual(len(namespace["catalog"]()), 6)
            for op, args in VALID:
                self.assertEqual(namespace["decide"](frame(op, args)), DENIED)


if __name__ == "__main__":
    unittest.main(verbosity=2)
