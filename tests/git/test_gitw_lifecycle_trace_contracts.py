#!/usr/bin/env python3
"""Structural guards for opt-in event-only lifecycle trace."""
from pathlib import Path
s=(Path(__file__).resolve().parents[2]/"widgets/GitW.qml").read_text()
assert 'Quickshell.env("POST_APOLLO_GIT_LIFECYCLE_TRACE") === "1"' in s
assert 'if (!gitLifecycleTraceEnabled)' in s
assert 'wallMs=" + Date.now()' in s
for page in ("Repository","History","Blame","Changes","Operations","Branches"):
    a=s.index("                    Loader {\n                        id: git"+page+"ViewLoader")
    b=s.index("\n                    }",a)
    block=s[a:b]
    for event in ("construct-enter","construct-return","loader-loaded","restore-return","retire-enter","retire-return"):
        assert 'root.traceGitLifecycle("'+page.lower()+'", "'+event+'"' in block,(page,event)
    assert block.index('"construct-enter"') < block.index("active = true;") < block.index('"construct-return"')
    assert block.index('"retire-enter"') < block.index(".active = false;") < block.index('"retire-return"')
    assert block.count("Timer {")==1
    assert block.count("root.gitLifecycleTraceEnabled === true")==6
for event in ("open-handler-enter","open-handler-return","close-handler-enter","close-handler-return"):
    assert '"'+event+'"' in s
print("GitW lifecycle trace source guards PASS")
