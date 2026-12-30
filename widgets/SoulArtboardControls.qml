import QtQuick
import "../components"

Item{
    id:panel
    objectName:"soulArtboardControls"
    required property var doc
    required property var canvas
    signal closeRequested()
    clip:true
    Rectangle{anchors.fill:parent;color:Colors.black;opacity:.98}
    PrismBorderGlow{anchors.fill:parent;flameMode:true;compact:true;strength:1.0}
    Flickable{
        id:scroll;anchors.fill:parent;anchors.margins:4;anchors.rightMargin:bar.reservedExtent+4
        clip:true;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
        contentWidth:width;contentHeight:body.implicitHeight
        Column{
            id:body;width:scroll.width;spacing:3
            Row{
                width:parent.width;height:24;spacing:3
                GohuText{width:Math.max(1,parent.width-44);height:parent.height;text:"ARTBOARDS // "+panel.doc.boardIds.length;color:Colors.white;font.pixelSize:11;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight}
                ModeButton{objectName:"soulArtboardControlsClose";width:41;height:parent.height;textOnly:true;bordered:false;labelFontSize:9;labelText:"BACK";onTriggered:panel.closeRequested()}
            }
            Row{
                width:parent.width;height:24;spacing:2
                ModeButton{objectName:"soulArtboardNew";width:(parent.width-4)/3;height:parent.height;textOnly:true;bordered:false;labelFontSize:9;labelText:"NEW";enabled:panel.doc.boardIds.length<panel.doc.maxBoards;onTriggered:panel.canvas.spawnHere()}
                ModeButton{objectName:"soulArtboardDelete";width:(parent.width-4)/3;height:parent.height;textOnly:true;bordered:false;labelFontSize:9;labelText:"DELETE";enabled:!!panel.doc.selectedBoard;onTriggered:panel.doc.deleteSelected()}
                ModeButton{objectName:"soulArtboardRestore";width:(parent.width-4)/3;height:parent.height;textOnly:true;bordered:false;labelFontSize:9;labelText:"RESTORE";enabled:!!panel.doc.deleted;onTriggered:panel.doc.restoreDeleted()}
            }
            GohuText{width:parent.width;text:"CLOSED // "+panel.doc.closedIds.length;color:Colors.rose;font.pixelSize:10;visible:panel.doc.closedIds.length>0}
            Repeater{
                model:panel.doc.closedIds
                ModeButton{
                    required property string modelData
                    objectName:"soulArtboardReopen_"+modelData
                    width:body.width;height:24;textOnly:true;bordered:false;labelFontSize:9
                    labelText:"REOPEN SQUARE "+modelData.slice(7)
                    onTriggered:panel.doc.reopenTab(modelData)
                }
            }
            GohuText{width:parent.width;text:panel.doc.selectedId?panel.doc.selectedId.toUpperCase()+" // "+panel.doc.selectedBoard.x+", "+panel.doc.selectedBoard.y:"NO SELECTION";font.pixelSize:10;color:Colors.yellow;elide:Text.ElideRight}
            SoulNumberField{
                fieldId:"square";sourceKey:panel.doc.selectedId;label:"SIZE";width:parent.width;value:panel.doc.selectedBoard?.size??8;minimum:8;maximum:panel.doc.maxWorld
                enabled:!!panel.doc.selectedBoard;onValueRequested:value=>panel.doc.resizeSelected(value)
            }
            SoulNumberField{
                fieldId:"world-width";label:"WORLD W";width:parent.width;value:panel.doc.documentWidth;minimum:64;maximum:panel.doc.maxWorld
                onValueRequested:value=>panel.doc.setDocumentExtent("width",value)
            }
            SoulNumberField{
                fieldId:"world-height";label:"WORLD H";width:parent.width;value:panel.doc.documentHeight;minimum:64;maximum:panel.doc.maxWorld
                onValueRequested:value=>panel.doc.setDocumentExtent("height",value)
            }
            GohuText{width:parent.width;text:"CAMERA // "+(panel.doc.zoom*100).toFixed(panel.doc.zoom<.01?3:1)+"%";color:Colors.yellow;font.pixelSize:10;elide:Text.ElideRight}
            Row{
                width:parent.width;height:24;spacing:2
                ModeButton{objectName:"soulArtboardZoomOut";width:(parent.width-4)/3;height:parent.height;textOnly:true;bordered:false;labelFontSize:10;labelText:"−";onTriggered:panel.canvas.zoomCenter(panel.doc.zoom/1.25)}
                ModeButton{objectName:"soulArtboardZoomIn";width:(parent.width-4)/3;height:parent.height;textOnly:true;bordered:false;labelFontSize:10;labelText:"+";onTriggered:panel.canvas.zoomCenter(panel.doc.zoom*1.25)}
                ModeButton{objectName:"soulArtboardFit";width:(parent.width-4)/3;height:parent.height;textOnly:true;bordered:false;labelFontSize:9;labelText:"FIT";onTriggered:panel.canvas.fitDocument()}
            }
            SoulNumberField{fieldId:"pan-x";label:"GO X";width:parent.width;value:Math.round(panel.doc.cameraX);maximum:panel.doc.maxWorld;onValueRequested:value=>panel.canvas.setPan(value,panel.doc.cameraY)}
            SoulNumberField{fieldId:"pan-y";label:"GO Y";width:parent.width;value:Math.round(panel.doc.cameraY);maximum:panel.doc.maxWorld;onValueRequested:value=>panel.canvas.setPan(panel.doc.cameraX,value)}
            ModeButton{objectName:"soulArtboardCenter";width:parent.width;height:24;textOnly:true;bordered:false;labelFontSize:9;labelText:"CENTER SELECTED";enabled:!!panel.doc.selectedBoard;onTriggered:panel.canvas.centerSelected()}
            GohuText{width:parent.width;text:panel.doc.notice;font.pixelSize:9;color:Colors.orange;wrapMode:Text.Wrap}
        }
    }
    NeonScrollBar{id:bar;flickable:scroll;geometryHost:panel;barAreaWidth:6;barHandleWidth:4;railWidth:2;railColor:Colors.orange;handleColor:Colors.rose}
}

