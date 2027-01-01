import QtQuick
import "../../widgets" as Widgets
Window {
    id: root
    width: 930;height: 230;visible:true;color:"#16051F"
    Widgets.CreationStationPaletteDraft { id:paletteDraft }
    Widgets.CreationStationPalettePane {
        x:8;y:8;width:root.width-16;height:root.height-16
        draft:paletteDraft
    }
    function editHue() { return paletteDraft.editHsv(.18,.8,.85); }
}
