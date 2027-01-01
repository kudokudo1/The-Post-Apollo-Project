import QtQuick
import "../components"
Item{
    id:root
    objectName:"soulCanvasScopedExportDialog"
    required property var doc
    required property var exporter
    required property string mode
    property var chosenIds:[]
    signal closeRequested()
    Component.onCompleted:Qt.callLater(()=>chosenIds=mode==="pages"?doc.openBoardIds.slice(0,8):[])
    Rectangle{anchors.fill:parent;color:Colors.black;opacity:.98}
    PrismBorderGlow{anchors.fill:parent;flameMode:true;compact:true}
    Column{anchors.fill:parent;anchors.margins:8;spacing:5
        Row{width:parent.width;height:26
            SoulMenuHashText{width:parent.width-exit.width;height:parent.height;verticalAlignment:Text.AlignVCenter;text:root.mode==="layer"?"EXPORT SINGLE LAYER":"EXPORT MULTIPLE PAGES";color:Colors.yellow;font.pixelSize:10}
            CrossCloseButton{id:exit;height:parent.height;width:height*17/16;onCloseRequested:root.closeRequested()}
        }
        SoulMenuHashText{width:parent.width;wrapMode:Text.Wrap;color:Colors.white;font.pixelSize:9;text:root.mode==="layer"?"Selected visible artwork only, exact local mask and alpha. No paper, guides or hidden sibling pigment.":"Choose 2–8 open canvases. Separate PNG copies in current tab order, exact independent dimensions and artwork alpha."}
        SoulMenuHashText{width:parent.width;visible:root.mode==="layer";height:visible?implicitHeight:0;wrapMode:Text.Wrap;color:Colors.cyan;font.pixelSize:10;text:doc.selectedLayer(doc.selectedBoard)?.name??"NO SELECTED LAYER"}
        Flickable{id:list;width:parent.width;height:root.mode==="pages"?Math.max(85,parent.height-145):0;visible:height>0;clip:true;contentWidth:width;contentHeight:pageRows.implicitHeight
            Column{id:pageRows;width:list.width;spacing:3
                Repeater{model:root.mode==="pages"?doc.openBoardIds:[]
                    SoulSettingsModeButton{required property string modelData;objectName:"soulExportPage_"+modelData;width:pageRows.width;height:25;textOnly:true;labelFontSize:9;labelText:doc.label(modelData);selected:root.chosenIds.includes(modelData);interactive:!exporter.busy&&(selected||root.chosenIds.length<8);onTriggered:root.chosenIds=selected?root.chosenIds.filter(id=>id!==modelData):root.chosenIds.concat([modelData])}
                }
            }
        }
        SoulSettingsModeButton{objectName:"soulScopedExportOpenApp";width:parent.width;height:30;textOnly:true;labelText:root.mode==="layer"?"OPEN LAYER IN APP":"OPEN PAGES IN APP";interactive:!exporter.busy&&(root.mode==="layer"?!!doc.selectedLayer(doc.selectedBoard):root.chosenIds.length>=2);onTriggered:if(root.mode==="layer")exporter.startScopeApplication();else exporter.startPagesApplication(doc.openBoardIds.filter(id=>root.chosenIds.includes(id)))}
        SoulMenuHashText{width:parent.width;color:Colors.cyan;font.pixelSize:9;wrapMode:Text.Wrap;text:exporter.notice}
        SoulCancelButton{width:parent.width;height:24;visible:exporter.canCancel;label:"CANCEL EXPORT";onTriggered:exporter.cancel()}
    }
}
