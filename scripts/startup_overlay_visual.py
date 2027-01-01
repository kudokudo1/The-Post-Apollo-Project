"""Cairo implementation of the Notifications toast and Omnitrix visual recipe."""
from pathlib import Path
import re

# Same fixed card, outer Wayland top/right margin, and near/far glow
# as modules/Notifications.qml; no QML renderer or notification machinery.
SIZE, MARGINS, CARD = (444, 164), (2, 3), (12, 2, 420, 150)
EXPANDED, POCKET = (444, 349), (12, 2, 420, 335)
DISCLOSE, CLOSE = (321, 10, 78, 23), (403, 10, 24, 23)
GLOW = ((12, .14), (4, .55))
DEFAULT_INK = {"black": "#1B0623", "dark": "#16051F", "orange": "#ED981A",
               "cyan": "#55CFCA", "white": "#DCF3FA", "omnitrix": "#00F782",
               "red": "#D16041"}
# components/CrossCloseButton.qml owns the close glyph (its one-line
# rollback); this is only the fallback if that file cannot be read. Label
# pixel size is width*20/34; Jomolhari is the face that carries U+0F12.
CROSS, CROSS_FONT = "\u0F12\uFE0E", "Jomolhari"
# ActionButton red recipe at rest: wide (10px, .22) and soft (3px, .48) glow.
CROSS_GLOW = ((10, .22), (3, .48))


def palette(root):
    try:
        source = (Path(root) / "components/Colors.qml").read_text()
    except (UnicodeError, OSError):
        source = ""
    found = dict(re.findall(r'\bproperty color (\w+):\s*"(#[0-9A-Fa-f]{6})"', source))
    return {name: tuple(int(found.get(name, fallback)[i:i+2], 16)/255 for i in (1,3,5))
            for name, fallback in DEFAULT_INK.items()}


def cross_glyph(root):
    """The label of components/CrossCloseButton.qml, escapes decoded."""
    try:
        source = (Path(root) / "components/CrossCloseButton.qml").read_text(encoding="utf-8")
    except (UnicodeError, OSError):
        return CROSS
    found = re.search(r'(?m)^\s*label:\s*"((?:\\u[0-9A-Fa-f]{4}|[^"\\])+)"\s*$', source)
    if not found:
        return CROSS
    return re.sub(r"\\u([0-9A-Fa-f]{4})", lambda m: chr(int(m.group(1), 16)), found.group(1))


def energy_bar(cr, cairo, colors, rect, percent, failed=False):
    """EnergyProgressFace / EnergyBeamFlow: recessed track, dark-to-green
    voltage gradient with light stripes and a broad rounded optical head.
    Its failure phase swaps the green ink and the chassis line for red."""
    ink, dark = colors["red" if failed else "omnitrix"], colors["dark"]
    bx, by, bw, bh = rect
    inset = min(1+min(6,3*bh/34),bw/4,bh/4)
    cr.set_source_rgb(*dark)
    cr.rectangle(bx,by,bw,bh); cr.fill()
    cr.set_line_width(1)
    cr.set_source_rgba(*ink,.82)
    cr.rectangle(bx+.5,by+.5,bw-1,bh-1); cr.stroke()
    fx,fy,iw,ih=bx+inset,by+inset,bw-2*inset,bh-2*inset
    if percent <= 0:
        return
    head = fx + min(100, percent) * iw / 100
    trail = fx
    cr.save()
    cr.rectangle(fx,fy,head-fx,ih); cr.clip()
    gradient=cairo.LinearGradient(0,fy,0,fy+ih)
    for stop,mix in ((0,1),(.18,.42),(.5,.80),(.82,.42),(1,1)):
        gradient.add_color_stop_rgba(stop,*(a+(b-a)*mix for a,b in zip(dark,ink)),1)
    cr.set_source(gradient)
    cr.rectangle(trail,fy,head-trail,ih); cr.fill()
    cr.set_source_rgba(*colors["white"],.075)
    for row in range(3,int(ih)-1,4):
        cr.rectangle(trail,fy+row,head-trail,1); cr.fill()
    cr.translate(head,fy+ih/2); cr.scale(min(bh*.93,iw*.48),bh*.72)
    orb=cairo.RadialGradient(0,0,0,0,0,1)
    for stop,color,alpha in ((0,colors["white"],1),(.26,ink,.95),(.62,ink,.48),(1,ink,0)):
        orb.add_color_stop_rgba(stop,*color,alpha)
    cr.set_source(orb); cr.paint()
    cr.restore()


def cross_close(cr, cairo, colors, rect, pressed=False, glyph=CROSS):
    """components/CrossCloseButton.qml at rest: black face, red rim and glow, white cross.
    Pressed follows its red-button rule: red fill, black rim and glyph."""
    red, black = colors["red"], colors["black"]
    bx, by, bw, bh = rect
    cr.set_line_width(1)
    for spread, alpha in CROSS_GLOW:
        for offset in range(spread, 0, -1):
            cr.set_source_rgba(*red, alpha*(1-(offset-1)/spread)**2/2)
            cr.rectangle(bx-offset+.5, by-offset+.5, bw+2*offset-1, bh+2*offset-1)
            cr.stroke()
    cr.set_source_rgb(*(red if pressed else black))
    cr.rectangle(bx, by, bw, bh); cr.fill()
    cr.set_source_rgb(*(black if pressed else red))
    cr.rectangle(bx+.5, by+.5, bw-1, bh-1); cr.stroke()
    cr.set_source_rgb(*(black if pressed else colors["white"]))
    try:
        import gi
        gi.require_foreign("cairo")
        gi.require_version("Pango", "1.0")
        gi.require_version("PangoCairo", "1.0")
        from gi.repository import Pango, PangoCairo
    except (ImportError, ValueError):
        return
    layout = PangoCairo.create_layout(cr)
    font = Pango.FontDescription.from_string(CROSS_FONT)
    font.set_absolute_size(round(bw*20/34) * Pango.SCALE)
    layout.set_font_description(font)
    layout.set_text(glyph, -1)
    # Center the glyph's ink, not its line box: Jomolhari's ink sits low.
    ink, _ = layout.get_pixel_extents()
    cr.move_to(bx + (bw-ink.width)/2 - ink.x, by + (bh-ink.height)/2 - ink.y)
    PangoCairo.show_layout(cr, layout)


def render(cr, cairo, colors, elapsed, label, percent, panel_count, diagnostics=None,
           failed=False, close_pressed=False, glyph=CROSS, milestone_summary=""):
    rim = colors["orange"]
    x,y,w,h = POCKET if diagnostics is not None else CARD
    cr.set_operator(cairo.OPERATOR_SOURCE)
    cr.set_source_rgba(0,0,0,0)
    cr.paint()
    cr.set_operator(cairo.OPERATOR_OVER)
    cr.set_line_width(1)
    for spread,alpha in GLOW:
        for offset in range(spread,0,-1):
            cr.set_source_rgba(*rim,alpha*(1-(offset-1)/spread)**2/2)
            cr.rectangle(x-offset+.5,y-offset+.5,w+2*offset-1,h+2*offset-1)
            cr.stroke()
    cr.set_source_rgb(*colors["black"])
    cr.rectangle(x,y,w,h); cr.fill()
    cr.set_source_rgb(*rim)
    cr.rectangle(x+.5,y+.5,w-1,h-1); cr.stroke()
    cr.select_font_face("sans",cairo.FONT_SLANT_NORMAL,cairo.FONT_WEIGHT_NORMAL)
    for baseline,size,token,text in ((21,10,"cyan","POST APOLLO  //  STARTUP"),
            (52,18,"orange","Loading Post Apollo"),
            (75,14,"red" if failed else "white",f"{label}  //  {percent}%"),
            (132 if milestone_summary else 137,10,"cyan",f"ELAPSED  //  {elapsed:.2f} s")):
        cr.set_source_rgb(*colors[token]); cr.set_font_size(size)
        cr.move_to(x+15,baseline); cr.show_text(text)

    if panel_count is not None:
        stages = f"PANELS  //  {panel_count}/2 ({panel_count * 50}%)"
        cr.set_font_size(10)
        cr.move_to(x+w-15-cr.text_extents(stages).x_advance,132 if milestone_summary else 137)
        cr.show_text(stages)

    if milestone_summary:
        cr.set_source_rgb(*colors["cyan"]); cr.set_font_size(9)
        cr.move_to(x+15,145); cr.show_text(milestone_summary)

    def control(rect, text):
        bx, by, bw, bh = rect
        cr.set_source_rgba(*colors["cyan"], .75)
        cr.rectangle(bx+.5,by+.5,bw-1,bh-1); cr.stroke()
        cr.set_source_rgb(*colors["white"])
        cr.set_font_size(9)
        cr.move_to(bx+(bw-cr.text_extents(text).x_advance)/2, by+15)
        cr.show_text(text)
    control(DISCLOSE, "COLLAPSE" if diagnostics is not None else "DETAILS")
    if diagnostics is not None:
        cr.set_source_rgba(*rim,.6)
        cr.rectangle(x+15,150,w-30,1);cr.fill()
        cr.set_source_rgb(*colors["cyan"]); cr.set_font_size(9)
        cr.move_to(x+15,166); cr.show_text("STARTUP DIAGNOSTICS  //  ELAPSED TO VERIFICATION")
        for n, (title, boundary, status, duration, fraction, row_failed) in enumerate(diagnostics):
            row_top = 183 + n * 38
            done = fraction >= 1 and not row_failed
            cr.set_source_rgb(*colors["white"]); cr.set_font_size(12)
            cr.move_to(x+15,row_top); cr.show_text(title)
            timing = status if duration is None else f"{status}  //  {duration:.2f} s"
            tone = "red" if row_failed else "omnitrix" if done else "cyan"
            cr.set_source_rgb(*colors[tone]); cr.set_font_size(9)
            cr.move_to(x+w-15-cr.text_extents(timing).x_advance,row_top); cr.show_text(timing)
            cr.set_source_rgb(*colors["cyan"])
            cr.move_to(x+15,row_top+12); cr.show_text(boundary)
            energy_bar(cr, cairo, colors, (x+15,row_top+17,w-30,9), fraction*100, row_failed)

    energy_bar(cr, cairo, colors, (x+15,93,w-30,23), percent, failed)
    cross_close(cr, cairo, colors, CLOSE, close_pressed, glyph)
