.pragma library

// Presentation-only; exact clock strings remain source/copy values.
// A genuine AM/PM time gets white numeric ink and a mode-specific halo.
// Never reinterpret relative, unknown or arbitrary text as a timestamp.
function periodMarkup(value,use24Hour,white,cyan,orange,mask) {
    var tone=use24Hour?orange:cyan;
    var match=/^(\d{1,2}(?::\d{2})?(?::\d{2})?)(\s+)(AM|PM)$/.exec(String(value));
    if (!match) return null;
    return "<font color='"+(mask?tone:white)+"'>"+match[1]+"</font>"+match[2]+"<font color='"+tone+"'>"+match[3]+"</font>";
}
