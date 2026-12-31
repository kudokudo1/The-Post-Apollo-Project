import QtQuick
import "../components"
Item{
    id:root
    required property var exporter
    required property var doc
    required property var canvas
    property string format:"png"
    property var archive:null
    readonly property bool printCanvas:!!doc.printMark(doc.selectedBoard)
    signal closeRequested()
    Rectangle{anchors.fill:parent;color:Colors.black;opacity:.98}
    PrismBorderGlow{anchors.fill:parent;flameMode:true;compact:true}
    Flickable{
        id:view;anchors.fill:parent;anchors.margins:8;anchors.rightMargin:18
        contentWidth:width;contentHeight:body.implicitHeight;clip:true;boundsBehavior:Flickable.StopAtBounds
        Column{
            id:body;width:view.width;spacing:5
            Row{
                width:parent.width;height:25
                SoulMenuHashText{width:parent.width-exitButton.width;height:parent.height;verticalAlignment:Text.AlignVCenter;text:"EXPORT CANVAS";color:Colors.yellow;font.pixelSize:11}
                CrossCloseButton{id:exitButton;objectName:"soulExportBack";height:parent.height;width:height*17/16;activeFocusOnTab:true;keyboardSelected:activeFocus;onCloseRequested:root.closeRequested();Keys.onReturnPressed:e=>{root.closeRequested();e.accepted=true};Keys.onSpacePressed:e=>{root.closeRequested();e.accepted=true}}
            }
            SoulMenuHashText{width:parent.width;literalValues:[doc.label(doc.selectedId)];text:doc.label(doc.selectedId)+" // "+doc.boardWidth(doc.selectedBoard)+" × "+doc.boardHeight(doc.selectedBoard)+" px";color:Colors.white;font.pixelSize:10;wrapMode:Text.Wrap}
            ModeButton{objectName:"soulExportPrintTiff";width:parent.width;height:30;visible:root.printCanvas&&!!root.archive;textOnly:true;labelText:doc.printComposite(doc.selectedBoard)?.cmyk?.version>=2?"EXPORT CMYK + ALPHA TIFF":"EXPORT SEPARATED CMYK TIFF";enabled:visible&&!root.archive.busy;onTriggered:root.archive.exportPrint()}
            ModeButton{width:parent.width;height:visible?30:0;visible:root.printCanvas&&!!root.archive&&doc.printComposite(doc.selectedBoard)?.cmyk?.version>=2;textOnly:true;labelText:"EXPORT ON WHITE TIFF";enabled:visible&&!root.archive.busy;onTriggered:root.archive.exportPrint(true)}
            SoulMenuHashText{width:parent.width;modelInk:true;visible:root.printCanvas;text:"Below formats export RGB display proof only. CMYK TIFF retains exact print channels and embedded ICC.";color:Colors.yellow;font.pixelSize:9;wrapMode:Text.Wrap}
            Grid{
                width:parent.width;columns:2;spacing:3
                Repeater{
                    model:[{id:"png",name:"PNG"},{id:"jpeg",name:"JPEG"},{id:"webp",name:"WebP"},{id:"svg",name:"SVG (flattened)"}]
                    ModeButton{
                        required property var modelData
                        objectName:"soulExportFormat_"+modelData.id;width:(body.width-3)/2;height:24;textOnly:true;labelFontSize:10
                        labelText:modelData.name;selected:root.format===modelData.id
                        interactive:!root.exporter.busy;onTriggered:root.format=modelData.id
                    }
                }
            }
            SoulMenuHashText{width:parent.width;color:Colors.cyan;font.pixelSize:9;wrapMode:Text.Wrap
                text:root.format==="svg"?"SVG embeds exact flattened PNG artwork; not editable vector paths.":root.format==="jpeg"?"JPEG is opaque only; use PNG or WebP for true alpha.":"Artwork only (alpha) preserves actual artwork alpha."}
            ModeButton{objectName:"soulExportWithBackground";width:parent.width;height:30;textOnly:true;labelText:"Save with Background";labelFontSize:11;interactive:!root.exporter.busy;onTriggered:root.exporter.start(root.format,"paper",root.canvas)}
            SoulMenuHashText{width:parent.width;color:Colors.white;font.pixelSize:9;wrapMode:Text.Wrap;text:""+(doc.selectedBoard?.metadata?.paperColor?("Intentional paper "+doc.selectedBoard.metadata.paperColor+"."):"No paper selected: this choice explicitly fills white.")+" Never saves the guide."}
            ModeButton{objectName:"soulExportWithTransparency";width:parent.width;height:30;textOnly:true;labelText:"Save with Transparency";labelFontSize:11;interactive:!root.exporter.busy;onTriggered:root.exporter.start(root.format,"guide",root.canvas)}
            SoulMenuHashText{width:parent.width;color:Colors.white;font.pixelSize:9;wrapMode:Text.Wrap;text:"Bake current guide density and actual checker/star/AstroTerm positions over the Post Apollo black backing. Excludes paper and editing controls."}
            ModeButton{objectName:"soulExportTrueAlpha";width:parent.width;height:30;textOnly:true;labelText:"Artwork only (alpha)";labelFontSize:11;interactive:!root.exporter.busy&&root.format!=="jpeg";opacity:root.format==="jpeg"?.45:1;onTriggered:root.exporter.start(root.format,"alpha",root.canvas)}
            SoulMenuHashText{width:parent.width;color:Colors.white;font.pixelSize:9;wrapMode:Text.Wrap;text:"Artwork only. No paper or visible guide; actual transparent pixels."}
            SoulMenuHashText{objectName:"soulExportNotice";width:parent.width;color:Colors.cyan;font.pixelSize:9;wrapMode:Text.Wrap;text:root.printCanvas?root.archive?.notice??root.exporter.notice:root.exporter.notice}
            SoulCancelButton{objectName:"soulExportCancel";width:parent.width;height:24;label:"CANCEL EXPORT";visible:root.exporter.canCancel;onTriggered:root.exporter.cancel()}
            SoulMenuHashText{width:parent.width;color:Colors.rose;font.pixelSize:9;wrapMode:Text.Wrap;text:"New local file only. Up to 16,777,216 pixels, 8192 px per side; preserves native Canvas document."}
        }
    }
    NeonScrollBar{flickable:view;geometryHost:root;handleStyle:"star";starSceneGraphRenderer:true;railWidth:2;railColor:Colors.orange;handleColor:Colors.rose;railGlowEnabled:false;handleGlowEnabled:false}
}
