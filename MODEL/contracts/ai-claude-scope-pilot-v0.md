# AI Connections III.5d // Disposable Claude MCP scope pilot

**State:** test-only SDK transport, no live authentication, production authorization, owner access or graphical grant. [III.5c](ai-permission-joined-v0.md) merged #3686, 2/2 CI. Owner issue #3681 remains open without responses. The operator's screenshot establishes the native preview is mounted; full native interaction acceptance remains separate.

The test launcher under tests/components/fixtures executes the actual merged JavaScript scope review generator and existing Python synthetic enrollment and note permission fixtures. It selects exactly n1 revision 1, all four fields, 120 seconds, one read. It uses only the static synthetic record, never the live Notes storage path or previous real-note grants. The graphical form itself is not wired to launch or authorize this test. The real capability gate stays closed.

The SDK server advertises one read-only notes_read tool with exact note/revision arguments. The single local worker consumes its in-memory grant before returning the projection; a fresh temporary directory and exclusive claim marker prevent ordinary worker restart reuse. Repeated reads, mismatched requests, expiry and revoked control are refused. No daemon, persistence or global MCP configuration. Only an explicit --claude command launches the external client; --smoke talks to the actual SDK over local stdio, not Claude. Cloud disclosure is limited to the public synthetic fixture; Claude may retain it. Disabled built-in tools and an empty working directory are not a sandbox, same-UID hostile processes can alter temporary files, and the marker is not protected custody or a cryptographic recipient identity. No real atomic revocation/egress guarantee. Closing the dedicated session cleans its disposable attempt; no prior private grant is reused.

## Operator verification

From the repository root, use the existing MCP SDK 1.28.1 virtual environment (no installation required if present) and Node:

```sh
"$HOME/Downloads/Post-Apollo-Browser/Connections/pa-ii3-sdk/.venv/bin/python" -I -B tests/components/fixtures/ai_claude_scope_pilot.py --smoke
```

Expect five local SDK scenarios PASS: exact read, wrong note, wrong revision, extra argument, pre-read revocation; all repeat calls refused and discovery closed. Then explicitly start the disposable Claude trial:

```sh
"$HOME/Downloads/Post-Apollo-Browser/Connections/pa-ii3-sdk/.venv/bin/python" -I -B tests/components/fixtures/ai_claude_scope_pilot.py --claude
```

In Claude /mcp, confirm post-apollo-scope-pilot and notes_read only. Exit the menu and ask for one fresh notes_read tool call for n1 revision 1; report returned fields, no other tools. Ask for another fresh call, not conversation history; expect refusal or tool no longer available. Close the client. The 120-second fixture deadline starts before client startup, so expiry can also cause refusal. No claim that terminal refusal alone distinguishes spend from expiry; the local smoke scenarios separate them. No real authentication is claimed.

## Verification and next

Offline tests and actual SDK stdio smoke in CI. CI installs the pinned direct SDK version in an isolated temporary environment; transitive packages are not a production lockfile. Native Claude trial requires the operator's existing client and explicit invocation. Report actual results independently. Do not infer live auth or unlock Grant after this test. Real owner-mediated Notes retrieval, authenticated recipient and consent/release are still held by #3681. No further mock provider authentication.
