#!/usr/bin/env python3
"""Bounded SVG input, retained editable typed vectors, durable owner roundtrip."""
import copy,hashlib,sys,tempfile,subprocess,json
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"scripts/hologram"))
import svg_form_candidate as svg
import profile_store_candidate as owner
import vector_contour_contract as vector
S='http://www.w3.org/2000/svg'
RAW=f'<svg xmlns="{S}" viewBox="0 0 300 150"><path fill="#FF8800" fill-rule="evenodd" d="M10 10 H140 V140 H10 Z M40 40 H110 V110 H40 Z"/><g transform="translate(170 20) scale(1.2)"><circle fill="#00CCCC" cx="45" cy="45" r="35"/></g></svg>'.encode()
receipt=svg.candidate(RAW)
a=receipt['assembly']; parts=a['shapes']
assert len(parts)==2 and receipt['sourceSha256']==hashlib.sha256(RAW).hexdigest()
assert parts[0]['vectorContour']['fillRule']=='evenodd'
assert parts[1]['vectorContour']['color']=='#00CCCC'
assert all(vector.validate(p['vectorContour']) for p in parts)
def refusal(raw):
    try:svg.candidate(raw)
    except owner.Rejected:return
    raise AssertionError(raw)
for body in ('<script>alert(1)</script>','<image href="https://external.test/image"/>','<rect x="1" y="1" width="2" height="2" style="fill:red"/>','<rect width="2" height="2" fill="url(#g)"/>','<path d="M1 1 A2 2 0 0 1 4 4 Z"/>','<rect width="3" height="3" stroke="red"/>','<g transform="rotate(20)"><circle r="1"/></g>','<path d="M1 1 L2 2"/>','<rect width="1" height="1"/>'*7):
    refusal(f'<svg xmlns="{S}" viewBox="0 0 10 10">{body}</svg>'.encode())
refusal(f'<!DOCTYPE svg [<!ENTITY x SYSTEM "file:///etc/passwd">]><svg xmlns="{S}" viewBox="0 0 10 10">&x;</svg>'.encode())
with tempfile.TemporaryDirectory() as t:
    root=Path(t);source=root/'fixture.svg';source.write_bytes(RAW)
    assert svg.read_svg(str(source))==RAW
    alias=root/'symlink.svg';alias.symlink_to(source)
    try:svg.read_svg(str(alias))
    except owner.Rejected:pass
    else:raise AssertionError("symlink")
    import os
    os.link(source,root/'hardlink.svg')
    try:svg.read_svg(str(source))
    except owner.Rejected:pass
    else:raise AssertionError("hardlink")
    (root/'hardlink.svg').unlink()
    output=subprocess.run([sys.executable,str(Path(svg.__file__).with_name("creation_svg_picker.py")),"--drop",str(source)],capture_output=True,check=True,text=True)
    assert json.loads(output.stdout)==receipt
    store=root/'store';store.mkdir(mode=0o700);initial=owner.run(str(store),{"operation":"initialize"})
    doc={"kind":"hologram-canvas-form","version":1,"id":"canvas-draft","revision":0,"assembly":a}
    def save(state,doc,ref=None):
        return owner.run(str(store),{"operation":"publish-form","id":"svg-fixture","displayName":"Editable SVG",
             "sourceRef":ref,"draft":doc,"expectedGeneration":state["state"]["generation"],"expectedStateSha256":state["stateSha256"]})
    first=save(initial,doc);ref=first['published']
    assert owner.run(str(store),{"operation":"open","ref":ref})['document']['assembly']==a
    changed=copy.deepcopy(doc);changed['assembly']['shapes'][1]['vectorContour']['color']='#112233'
    second=save(first,changed,ref)
    assert owner.run(str(store),{"operation":"open","ref":second["published"]})["document"]["assembly"]==changed['assembly']
    assert owner.run(str(store),{"operation":"open","ref":ref})["document"]["assembly"]==a
print("PASS: exact typed vector, drop file custody, unsafe structures refused, named immutable Form save/reopen and independent color revision")
