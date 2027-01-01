import QtQuick
import QtQuick.Window
import "../../widgets" as W
Window{
    id:root;width:320;height:650;visible:true
    property string requested:""
    W.SoulCanvasDocumentMenu{anchors.fill:parent;canClose:true;canExportPages:true
        onSaveRequested:root.requested="save";onSaveAsRequested:root.requested="save-as";onExportRequested:root.requested="export";onExportLayerRequested:root.requested="export-layer";onExportPagesRequested:root.requested="export-pages";onOpenFileRequested:root.requested="open-file";onCatalogRequested:root.requested="recent"}
}
