import QtQuick

// Filename ink is printed on the supplied existing physical rules, in
// priority order, rather than adding captions or covering the hub.
Item {
    id: root
    required property string fileName
    required property var view
    required property var rules
    required property color ink
    property real nominalPixelSize: 6.25
    readonly property string text:fileName // semantic full name, print uses measured physical rules
    readonly property real s: width/view[2]
    readonly property int inkPixelSize: Math.max(1,Math.round(s*nominalPixelSize))
    readonly property var printed: fitLines(fileName, rules, s, measure.font.pixelSize)
    Accessible.ignored:true
    FontMetrics {
        id: measure
        font.family:"sans-serif"
        font.bold:true
        font.pixelSize:root.inkPixelSize
    }
    // Qt's text engine elides at native Unicode grapheme boundaries. For
    // the first two rules recover the exact source prefix without the
    // artificial ellipsis; allow that glyph's width to be used as name ink.
    function nativePrefix(rest,span,last) {
        const ellipsis="…";
        let proposed=measure.elidedText(rest,Qt.ElideRight,span+(last?0:measure.advanceWidth(ellipsis)));
        for(let attempt=0;attempt<2;attempt++){
            if(proposed.endsWith(ellipsis)){
                let prefix=proposed.slice(0,-1);
                // Qt may add shaping/directional marks immediately before
                // the ellipsis. Consume only a prefix of the actual name.
                while(prefix&&!rest.startsWith(prefix)&&/[\u200c-\u200f\u202a-\u202e\u2066-\u2069]$/.test(prefix))
                    prefix=prefix.slice(0,-1);
                if(rest.startsWith(prefix)&&measure.advanceWidth(prefix+(last?ellipsis:""))<=span)return prefix;
            }
            proposed=measure.elidedText(rest,Qt.ElideRight,span);
        }
        return "";
    }
    function fitLines(name,lines,scale,pixels) {
        // Single-line physical print: do not let filename control
        // characters change its geometry. The native name stays unchanged.
        let rest=String(name).replace(/[\r\n\t\u2028\u2029]/g," ");
        const output=[];
        for(let k=0;k<lines.length;k++){
            const span=Math.max(0,lines[k][2]*scale-2);
            if(!rest||span<=0){output.push("");continue}
            if(measure.advanceWidth(rest)<=span){output.push(rest);rest="";continue}
            const last=k===lines.length-1,suffix=last?"…":"";
            let prefix=nativePrefix(rest,span,last);
            // Prefer a whole word where doing so doesn't waste most of an
            // earlier physical rule. Preserve exact source characters.
            const space=prefix.lastIndexOf(" ");
            if(!last&&space>=prefix.length*.55)prefix=prefix.slice(0,space+1);
            output.push(last&&measure.advanceWidth(suffix)>span?"":prefix+suffix);
            rest=rest.slice(prefix.length);
        }
        return output;
    }
    Repeater {
        model:root.rules
        delegate:Text {
            required property int index
            required property var modelData
            objectName:"discNameRule_"+index
            x:(modelData[0]-root.view[0])*root.s
            y:(modelData[1]-root.view[1]-.75)*root.height/root.view[3]-baselineOffset
            width:modelData[2]*root.s
            text:root.printed[index]??""
            visible:text.length>0
            textFormat:Text.PlainText
            color:root.ink
            font:measure.font
            horizontalAlignment:Text.AlignHCenter
            Accessible.ignored:true
        }
    }
}
