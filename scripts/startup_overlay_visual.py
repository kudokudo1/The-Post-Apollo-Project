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
               "cyan": "#55CFCA", "white": "#DCF3FA", "omnitrix": "#00F782"}


def palette(root):
    try:
        source = (Path(root) / "components/Colors.qml").read_text()
    except (UnicodeError, OSError):
        source = ""
    found = dict(re.findall(r'\bproperty color (\w+):\s*"(#[0-9A-Fa-f]{6})"', source))
    return {name: tuple(int(found.get(name, fallback)[i:i+2], 16)/255 for i in (1,3,5))
            for name, fallback in DEFAULT_INK.items()}


def render(cr, cairo, colors, elapsed, label, percent, panel_count, diagnostics=None):
    rim, ink, dark = colors["orange"], colors["omnitrix"], colors["dark"]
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
            (52,18,"orange","Loading Post Apollo"), (75,14,"white",f"{label}  //  {percent}%"),
            (137,10,"cyan",f"ELAPSED  //  {elapsed:.2f} s")):
        cr.set_source_rgb(*colors[token]); cr.set_font_size(size)
        cr.move_to(x+15,baseline); cr.show_text(text)

    if panel_count is not None:
        stages = f"PANELS  //  {panel_count}/2 ({panel_count * 50}%)"
        cr.set_font_size(10)
        cr.move_to(x+w-15-cr.text_extents(stages).x_advance,137)
        cr.show_text(stages)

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
        control(CLOSE, "×")
        cr.set_source_rgba(*rim,.6)
        cr.rectangle(x+15,150,w-30,1);cr.fill()
        cr.set_source_rgb(*colors["cyan"]); cr.set_font_size(9)
        cr.move_to(x+15,166); cr.show_text("STARTUP DIAGNOSTICS  //  ELAPSED TO VERIFICATION")
        for n, (title, boundary, status, duration) in enumerate(diagnostics):
            row_top = 183 + n * 38
            done = status == "100%"
            cr.set_source_rgb(*colors["white"]); cr.set_font_size(12)
            cr.move_to(x+15,row_top); cr.show_text(title)
            timing = status if duration is None else f"{status}  //  {duration:.2f} s"
            cr.set_source_rgb(*colors["omnitrix" if done else "cyan"]); cr.set_font_size(9)
            cr.move_to(x+w-15-cr.text_extents(timing).x_advance,row_top); cr.show_text(timing)
            cr.set_source_rgb(*colors["cyan"])
            cr.move_to(x+15,row_top+12); cr.show_text(boundary)
            cr.set_source_rgba(*ink, 1 if done else .22)
            cr.rectangle(x+15,row_top+20,w-30,2); cr.fill()

    # EnergyProgressFace / EnergyBeamFlow: recessed track, dark-to-green
    # voltage gradient with light stripes and a broad rounded optical head.
    bx,by,bw,bh=x+15,93,w-30,23
    inset=min(1+min(6,3*bh/34),bw/4,bh/4)
    cr.set_source_rgb(*dark)
    cr.rectangle(bx,by,bw,bh); cr.fill()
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
