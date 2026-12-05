"""R1d3 fixture-only document reference projection. No filesystem URLs."""
import re
import notes_attachment_custody_fixture as custody
import notes_media_admission_fixture as media
TOKEN=re.compile(r"!\[([^\[\]\r\n]{0,120})\]\((asset:[0-9a-f]{64}\.(?:png|svg))\)")
def project(root, source):
    if type(source) is not str or len(source.encode("utf-16-le"))>131072:
        raise custody.Refused("DOCUMENT_LIMIT")
    rows=[]; fence=None
    for line in source.splitlines():
        f=re.match(r"^ {0,3}(`{3,}|~{3,})(.*)$",line)
        if f:
            if fence is None: fence=(f[1][0],len(f[1]))
            elif f[1][0]==fence[0] and len(f[1])>=fence[1] and not f[2].strip(): fence=None
            continue
        if fence or line.startswith((" ","\t",">","<")): continue
        m=TOKEN.fullmatch(line)
        if not m: continue
        if len(rows)>=32: raise custody.Refused("REFERENCE_LIMIT")
        label,ref=m.groups()
        try:
            raw=custody.resolve(root,ref)
            kind=ref.rsplit(".",1)[1]
            (media.png if kind=="png" else media.svg)(raw)
            rows.append({"label":label,"ref":ref,"kind":kind,"state":"ready","bytes":raw})
        except (custody.Refused,custody.authority.Rejected,OSError):
            rows.append({"label":label,"ref":ref,"state":"unavailable"})
    return rows
