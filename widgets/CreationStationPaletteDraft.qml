import QtQuick
import "../components" as Shared
import "../services/hologram/PalettePolicy.js" as PalettePolicy
import "CreationStationColorMath.js" as ColorMath

// In-memory editing only. The Hologram v2 role list and canonical Colors
// fallback already have an exact parity contract; no new palette owner,
// filesystem, subscription, active theme, or alpha/material authority.
QtObject {
    id: draft
    objectName: "creationStationPaletteDraft"
    readonly property var roleNames: PalettePolicy.names
    property var document: originalDraft()
    property string selectedRole: roleNames[0]
    property var hsv: ColorMath.fromHex(document.palette[selectedRole],0)
    property string pickerShape: "square"
    readonly property string selectedHex: document.palette[selectedRole]
    readonly property color selectedColor: selectedHex
    readonly property real hue: hsv.h
    readonly property real saturation: hsv.s
    readonly property real brightness: hsv.v
    function originalDraft() {
        let colors={};
        for (const name of PalettePolicy.names) colors[name]=String(Shared.Colors[name]).toUpperCase();
        const validated=PalettePolicy.normalize({version:2,id:"creation-station-draft",revision:0,palette:colors});
        return validated.ok ? validated.document : null;
    }
    function selectRole(name) {
        if (!document || roleNames.indexOf(name)<0) return false;
        selectedRole=name;
        hsv=ColorMath.fromHex(document.palette[name],hue);
        return true;
    }
    function selectShape(shape) {
        if (ColorMath.shapes.indexOf(shape)<0) return false;
        pickerShape=shape;
        return true;
    }
    function editHsv(h,s,v) {
        if (!document || !ColorMath.validHsv(h,s,v)) return false;
        const next={h:ColorMath.hueTurn(h),s:ColorMath.unit(s),v:ColorMath.unit(v)};
        const result=PalettePolicy.editColor(document,document.revision,selectedRole,
                                             ColorMath.hex(next.h,next.s,next.v));
        if (!result.ok) return false;
        // Keep the continuous HSV intention even when the quantized opaque
        // RGB value does not change (e.g. hue at zero saturation/value).
        hsv=next;
        if (result.changed) document=result.document;
        return true;
    }
}
