"""Build synthetic font for the isolated Credenza selection fixture."""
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
(work/"candidate/scripts/hologram/creation_font_picker.py").write_text((root/"scripts/hologram/creation_font_picker.py").read_text())
