"""Test-only overlay of pinned SwayPX #255 fixture. Never used at runtime."""
import pathlib, sys
target=pathlib.Path(sys.argv[1])
source=target.read_text()
needle='    if phase=="save":\n        (root/"expected-brave").write_text(json.dumps(rows))'
replacement='''    from test_machine_durable_windows_native import placement
    placement(phase,root,runtime,ipc[0],msg)
'''+needle
assert source.count(needle)==1
target.write_text(source.replace(needle,replacement))
