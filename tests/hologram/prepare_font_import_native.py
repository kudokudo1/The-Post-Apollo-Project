"""Build synthetic font and automate only the real GTK chooser in disposable copy."""
from pathlib import Path
import sys
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen

root,work=map(Path,sys.argv[1:])
valid,invalid=work/"selected.ttf",work/"invalid.ttf"
family="Post Apollo Synthetic Font Witness"
builder=FontBuilder(1000,isTTF=True)
builder.setupGlyphOrder([".notdef","block","space"])
builder.setupCharacterMap({ord(ch):"block" for ch in "AaBbCcDd0123456789/Quickfox"}|{32:"space"})
blank=TTGlyphPen(None).glyph();pen=TTGlyphPen(None)
pen.moveTo((100,0));pen.lineTo((700,0));pen.lineTo((700,730));pen.lineTo((100,730));pen.closePath()
builder.setupGlyf({".notdef":blank,"block":pen.glyph(),"space":blank})
builder.setupHorizontalMetrics({g:(800,0) for g in [".notdef","block","space"]})
builder.setupHorizontalHeader(ascent=900,descent=-200)
builder.setupNameTable({"familyName":family,"styleName":"Regular","uniqueFontIdentifier":family,
                       "fullName":family,"psName":"PostApolloSyntheticFontWitness"})
builder.setupOS2(sTypoAscender=900,sTypoDescender=-200,usWinAscent=900,usWinDescent=200)
builder.setupPost();builder.save(valid)
invalid.write_bytes(b"invalid font")
marker=work/"selection-count"
original=(root/"scripts/hologram/creation_font_picker.py").read_text()
# This isolated test script contains only synthetic files. Capture actual
# failure details in its disposable directory; production never logs paths.
original=original.replace("import base64",f"import sys\nsys.stderr=open({str(work/'picker.err')!r},'a',buffering=1)\nimport base64",1)
original=original.replace("except (ImportError,ValueError,RuntimeError):return 71","except (ImportError,ValueError,RuntimeError):\n        import traceback; traceback.print_exc();return 71")

automation=f"""
    from gi.repository import GLib
    marker=Path({str(marker)!r})
    count=int(marker.read_text()) if marker.exists() else 0
    marker.write_text(str(count+1))
    selected={str(valid)!r} if count==0 else {str(invalid)!r}
    selected_once=False
    def select_fixture():
        nonlocal selected_once
        if count>=2:
            dialog.response(Gtk.ResponseType.CANCEL)
            return False
        if not selected_once:
            selected_once=dialog.set_filename(selected)
            return True
        if dialog.get_filename()!=selected:
            return True
        dialog.response(Gtk.ResponseType.OK)
        return False
    GLib.timeout_add(200,select_fixture)
"""
needle='    try:\n        return dialog.get_filename() if dialog.run()'
assert needle in original
(work/"candidate/scripts/hologram/creation_font_picker.py").write_text(original.replace(needle,automation+needle))
