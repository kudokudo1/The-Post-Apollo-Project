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
    // Extras are independent draft-only swatches, not a change to the
    // thirteen required Hologram roles or its canonical document schema.
    property var customSwatches: []
    property var customSwatchIds: []
    property int nextCustomSwatch: 1
    // Presentation order is independent of Hologram's required role order.
    readonly property var railRoleOrder: [
        "red","orange","yellow","green","omnitrix","cyan","blue",
        "purple","magenta","rose","black","dark","white"
    ]
    readonly property var swatchNames: railRoleOrder.concat(customSwatchIds)
    readonly property bool canRemoveSelected: !!customSwatches.find(swatch=>swatch.id===selectedRole)
    property string selectedRole: roleNames[0]
    property var hsv: ColorMath.fromHex(document.palette[selectedRole],0)
    property string pickerShape: "square"
    readonly property string selectedHex: colorFor(selectedRole)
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
    function colorFor(name) {
        if (roleNames.indexOf(name)>=0) return document.palette[name];
        const extra=customSwatches.find(swatch=>swatch.id===name);
        return extra?extra.hex:"#000000";
    }
    function labelFor(name) {
        return roleNames.indexOf(name)>=0?name.toUpperCase():"COLOR "+name.slice(7);
    }
    function addSwatch() {
        const id="custom-"+nextCustomSwatch++;
        const next=customSwatches.concat([{id:id,hex:selectedHex}]);
        customSwatches=next;
        customSwatchIds=customSwatchIds.concat([id]);
        selectedRole=id;
        // Preserve continuous HSV of the duplicated current selection.
        return id;
    }
    function removeSelectedSwatch() {
        if (!canRemoveSelected) return false;
        const index=swatchNames.indexOf(selectedRole);
        const previous=swatchNames[index-1];
        const removed=selectedRole;
        const next=customSwatches.filter(swatch=>swatch.id!==selectedRole);
        selectRole(previous);
        customSwatches=next;
        customSwatchIds=customSwatchIds.filter(id=>id!==removed);
        return true;
    }
    function selectRole(name) {
        if (!document || swatchNames.indexOf(name)<0) return false;
        selectedRole=name;
        hsv=ColorMath.fromHex(colorFor(name),hue);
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
        if(canRemoveSelected) {
            const color=ColorMath.hex(next.h,next.s,next.v);
            if(color!==selectedHex)
                customSwatches=customSwatches.map(swatch=>swatch.id===selectedRole?{id:swatch.id,hex:color}:swatch);
            hsv=next;
            return true;
        }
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
