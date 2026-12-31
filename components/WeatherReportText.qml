import QtQuick

// Weather typography retains the original shaped, selectable face. A
// matching precolored mask is sampled only on RHI and only while visible;
// the source isn't painted, and the blur doesn't become a second face.
GohuText {
    id:root
    property bool glowEnabled:true
    property color glowColor:halo(color)
    property string glowText: textFormat===Text.StyledText ? haloMarkup(text) : text
    function halo(ink) {
        return ink===Colors.white?Colors.cyan:ink===Colors.green?Colors.omnitrix:ink===Colors.yellow?Colors.orange:ink;
    }
    function haloMarkup(markup,whiteHalo=glowColor) {
        return markup.replace(/<font color='(#[0-9a-fA-F]{6})'>/g,(_,ink)=>{
            const normalized=ink.toLowerCase();
            const tone=normalized===String(Colors.white)?whiteHalo:normalized===String(Colors.green)?Colors.omnitrix:normalized===String(Colors.yellow)?Colors.orange:normalized;
            return "<font color='"+tone+"'>";
        });
    }
    Loader {
        anchors.fill:parent
        z:-1
        active:root.glowEnabled&&root.visible&&root.width>0&&root.height>0&&root.text.length>0&&GraphicsInfo.api!==GraphicsInfo.Software
        sourceComponent:TextHashInkMask {
            glyph:root
            markup:root.glowText
            ink:root.glowColor
        }
    }
}
