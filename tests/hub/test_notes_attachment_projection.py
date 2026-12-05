import tempfile
from pathlib import Path
import notes_attachment_custody_fixture as a
import notes_attachment_projection_fixture as projection
svg=b'<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><rect x="0" y="0" width="10" height="10" fill="#ff0000"/></svg>'
with tempfile.TemporaryDirectory(prefix="pa-notes-r1d1-",dir="/tmp") as d:
    root=Path(d); marker=root/"fixture.marker";marker.write_text(a.MARKER);marker.chmod(0o600)
    ref=a.put(root,"svg",svg)
    token="![Diagram]("+ref+")"
    rows=projection.project(root,"# Report\n"+token+"\n"+token)
    assert len(rows)==2 and all(r["bytes"]==svg and r["state"]=="ready" for r in rows)
    for source in ["```md\n"+token+"\n```","~~~\n"+token+"\n~~~","> "+token,"    "+token,"![remote](https://example.com/a.svg)","![local](file:///etc/passwd)","inline "+token]:
        assert projection.project(root,source)==[],source
    missing="![Missing](asset:"+"0"*64+".svg)"
    assert projection.project(root,missing)[0]["state"]=="unavailable"
    invalid=a.put(root,"svg",b"not an svg")
    assert projection.project(root,"![Invalid]("+invalid+")")[0]["state"]=="unavailable"
    (root/"assets"/ref[6:]).write_bytes(b"tampered")
    assert projection.project(root,token)[0]["state"]=="unavailable"
    try:projection.project(root,(token+"\n")*33)
    except a.Refused as e:assert str(e)=="REFERENCE_LIMIT"
    else:raise AssertionError("reference bound")
    assert not (root/a.authority.SOURCE).exists()
print("R1d3 fixture reference projection: ready, missing, tampered, invalid, inert URLs and bounds PASS")
