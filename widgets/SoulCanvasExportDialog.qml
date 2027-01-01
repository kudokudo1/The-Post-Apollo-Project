import QtQuick
import "../components"
Item{
    id:root
    required property var exporter
    required property var doc
    required property var canvas
    property string format:"png"
    property bool applicationHandoff:false
    property var archive:null
    readonly property bool printCanvas:!!doc.printMark(doc.selectedBoard)
    readonly property var savedOutput:!printCanvas?doc.selectedBoard?.proofProfile??null:null
    readonly property bool savedOutputAvailable:!!savedOutput&&typeof doc.selectedBoard?.assetSources?.[savedOutput.digest]==="string"
    property bool convertOutput:false
    property bool embedIcc:!!doc.selectedBoard?.workingProfile
    readonly property var outputProfile:convertOutput&&savedOutputAvailable?savedOutput:null
    readonly property bool cmykOutput:outputProfile?.space==="CMYK"
    readonly property bool guideAllowed:!doc.selectedBoard?.workingProfile&&!outputProfile
    function formatAllowed(id){if(!outputProfile)return true;return cmykOutput?["jpeg","tiff"].includes(id):id!=="gif";}
    function changeOutput(checked){convertOutput=checked&&savedOutputAvailable;if(convertOutput){embedIcc=true;if(!formatAllowed(format))format=cmykOutput?"tiff":"png";}}
    function save(background){return exporter.start(format,background,canvas,false,null,outputProfile,format==="gif"?false:embedIcc);}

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
                SoulMenuHashText{width:parent.width-exitButton.width;height:parent.height;verticalAlignment:Text.AlignVCenter;text:root.applicationHandoff?"EXPORT TO APP":"SAVE AS";color:Colors.yellow;font.pixelSize:11}
                CrossCloseButton{id:exitButton;objectName:"soulExportBack";height:parent.height;width:height*17/16;activeFocusOnTab:true;keyboardSelected:activeFocus;onCloseRequested:root.closeRequested();Keys.onReturnPressed:e=>{root.closeRequested();e.accepted=true};Keys.onSpacePressed:e=>{root.closeRequested();e.accepted=true}}
            }
            SoulMenuHashText{width:parent.width;literalValues:[doc.label(doc.selectedId)];text:doc.label(doc.selectedId)+" // "+doc.boardWidth(doc.selectedBoard)+" × "+doc.boardHeight(doc.selectedBoard)+" px";color:Colors.white;font.pixelSize:10;wrapMode:Text.Wrap}
            ModeButton{objectName:"soulExportPrintTiff";width:parent.width;height:30;visible:!root.applicationHandoff&&root.printCanvas&&!!root.archive;textOnly:true;labelText:doc.printComposite(doc.selectedBoard)?.cmyk?.version>=2?"EXPORT CMYK + ALPHA TIFF":"EXPORT SEPARATED CMYK TIFF";enabled:visible&&!root.archive.busy;onTriggered:root.archive.exportPrint()}
            ModeButton{width:parent.width;height:visible?30:0;visible:!root.applicationHandoff&&root.printCanvas&&!!root.archive&&doc.printComposite(doc.selectedBoard)?.cmyk?.version>=2;textOnly:true;labelText:"EXPORT ON WHITE TIFF";enabled:visible&&!root.archive.busy;onTriggered:root.archive.exportPrint(true)}
            SoulMenuHashText{width:parent.width;modelInk:true;visible:root.printCanvas;text:"Below formats save RGB display proof only. CMYK TIFF retains exact print channels and embedded ICC.";color:Colors.yellow;font.pixelSize:9;wrapMode:Text.Wrap}
            Grid{
                width:parent.width;columns:2;spacing:3;visible:!root.applicationHandoff;height:visible?implicitHeight:0
                Repeater{
                    model:[{id:"png",name:"PNG"},{id:"jpeg",name:"JPEG"},{id:"webp",name:"WebP"},{id:"svg",name:"SVG (flattened)"},{id:"gif",name:"GIF (static)"},{id:"tiff",name:"TIFF"}]
                    ModeButton{
                        required property var modelData
                        objectName:"soulExportFormat_"+modelData.id;width:(body.width-3)/2;height:24;textOnly:true;labelFontSize:10
                        labelText:modelData.name;selected:root.format===modelData.id
                        interactive:!root.exporter.busy&&root.formatAllowed(modelData.id);onTriggered:root.format=modelData.id
                    }
                }
            }
            Column{
                width:parent.width;spacing:3;visible:!root.applicationHandoff&&!root.printCanvas
                SoulMenuHashText{width:parent.width;wrapMode:Text.Wrap;color:Colors.yellow;font.pixelSize:10;text:"COLOR PROFILE // "+(doc.selectedBoard?.workingProfile?.name??"sRGB source")}
                ApolloCheckBox{
                    objectName:"soulExportConvertOutputProfile";width:parent.width;height:24;text:"Convert to saved output ICC"
                    checked:root.convertOutput;enabled:root.savedOutputAvailable&&!root.exporter.busy
                    onToggled:root.changeOutput(checked)
                }
                SoulMenuHashText{width:parent.width;wrapMode:Text.Wrap;color:Colors.cyan;font.pixelSize:9;text:root.savedOutput?(root.savedOutput.name+" // "+root.savedOutput.space+" // "+root.savedOutput.intent):"Save a profile on Canvas in View → Color Profile to enable output conversion. Window-only proof is never exported."}
                ApolloCheckBox{
                    objectName:"soulExportEmbedIcc";width:parent.width;height:24;text:"Embed ICC profile";checked:root.embedIcc
                    enabled:root.format!=="gif"&&!root.exporter.busy
                    onToggled:root.embedIcc=checked
                }
                SoulMenuHashText{width:parent.width;wrapMode:Text.Wrap;color:Colors.white;font.pixelSize:9;text:root.cmykOutput?"CMYK output uses an opaque JPEG or TIFF. Original layers remain RGB."+(!root.embedIcc?" Without an ICC tag other apps may interpret these numbers differently.":""):root.format==="gif"?"GIF has no ICC support; actual color is converted to sRGB.":!root.embedIcc&&!!(root.outputProfile||doc.selectedBoard?.workingProfile)?"Without an ICC tag, other apps may interpret these numbers in a different color space.":root.outputProfile?"Actual one-way conversion to the saved output profile, not a screenshot.":"Keep source color values and optionally embed the source ICC."}
            }
            SoulMenuHashText{width:parent.width;color:Colors.cyan;font.pixelSize:9;wrapMode:Text.Wrap
                text:root.applicationHandoff?"Choose an installed local application to open a flattened PNG. The editable Canvas remains unchanged.":root.format==="svg"?"SVG embeds exact flattened PNG artwork; not editable vector paths.":["jpeg","gif"].includes(root.format)?"JPEG and static GIF save opaque artwork here; use PNG or WebP for true alpha.":"Artwork only (alpha) preserves actual artwork alpha."}
            ModeButton{id:savePaper;objectName:"soulExportWithBackground";width:parent.width;height:30;textOnly:true;labelText:root.applicationHandoff?"Open in App with Background":"Save with Background";labelFontSize:11;interactive:!root.exporter.busy;onTriggered:root.applicationHandoff?root.exporter.startApplication("paper",root.canvas):root.save("paper");customArtwork:!root.applicationHandoff;Accessible.name:labelText
                SaveActionContent{anchors.fill:parent;visible:savePaper.customArtwork;caption:savePaper.labelText;captionPixelSize:11;lightFace:Qt.colorEqual(savePaper.color,Colors.yellow);captionColor:lightFace?Colors.black:Colors.white;maximumCardHeight:22;maximumCardWidth:17}
            }
            SoulMenuHashText{width:parent.width;color:Colors.white;font.pixelSize:9;wrapMode:Text.Wrap;text:""+(doc.selectedBoard?.metadata?.paperColor?("Intentional paper "+doc.selectedBoard.metadata.paperColor+"."):"No paper selected: this choice explicitly fills white.")+" Never saves the guide."}
            ModeButton{id:saveGuide;objectName:"soulExportWithTransparency";width:parent.width;textOnly:true;visible:!root.applicationHandoff;height:visible?30:0;labelText:"Save with Transparency";labelFontSize:11;interactive:!root.exporter.busy&&root.guideAllowed;onTriggered:root.save("guide");customArtwork:true;Accessible.name:labelText
                SaveActionContent{anchors.fill:parent;visible:saveGuide.customArtwork;caption:saveGuide.labelText;captionPixelSize:11;lightFace:Qt.colorEqual(saveGuide.color,Colors.yellow);captionColor:lightFace?Colors.black:Colors.white;maximumCardHeight:22;maximumCardWidth:17}
            }
            SoulMenuHashText{width:parent.width;color:Colors.white;font.pixelSize:9;wrapMode:Text.Wrap;visible:!root.applicationHandoff;height:visible?implicitHeight:0;text:!root.guideAllowed?"Guide export is unavailable with selected ICC conversion. Use paper or actual alpha.":"Bake current guide density and actual checker/star/AstroTerm positions over the Post Apollo black backing. Excludes paper and editing controls."}
            ModeButton{id:saveAlpha;objectName:"soulExportTrueAlpha";width:parent.width;height:30;textOnly:true;labelText:root.applicationHandoff?"Open Artwork in App (alpha)":"Artwork only (alpha)";labelFontSize:11;interactive:!root.exporter.busy&&!root.cmykOutput&&!["jpeg","gif"].includes(root.format);opacity:(root.cmykOutput||["jpeg","gif"].includes(root.format))?.45:1;onTriggered:root.applicationHandoff?root.exporter.startApplication("alpha",root.canvas):root.save("alpha");customArtwork:!root.applicationHandoff;Accessible.name:labelText
                SaveActionContent{anchors.fill:parent;visible:saveAlpha.customArtwork;caption:saveAlpha.labelText;captionPixelSize:11;lightFace:Qt.colorEqual(saveAlpha.color,Colors.yellow);captionColor:lightFace?Colors.black:Colors.white;maximumCardHeight:22;maximumCardWidth:17}
            }
            SoulMenuHashText{width:parent.width;color:Colors.white;font.pixelSize:9;wrapMode:Text.Wrap;text:"Artwork only. No paper or visible guide; actual transparent pixels."}
            SoulMenuHashText{objectName:"soulExportNotice";width:parent.width;color:Colors.cyan;font.pixelSize:9;wrapMode:Text.Wrap;text:root.printCanvas&&!root.applicationHandoff?root.archive?.notice??root.exporter.notice:root.exporter.notice}
            SoulCancelButton{objectName:"soulExportCancel";width:parent.width;height:24;label:root.applicationHandoff?"CANCEL EXPORT":"CANCEL SAVE";visible:root.exporter.canCancel;onTriggered:root.exporter.cancel()}
            SoulMenuHashText{width:parent.width;color:Colors.rose;font.pixelSize:9;wrapMode:Text.Wrap;text:(root.applicationHandoff?"Explicit local app handoff only. ":"New local file only. ")+"Up to 16,777,216 pixels, 8192 px per side; preserves native Canvas document."}
        }
    }
    NeonScrollBar{flickable:view;geometryHost:root;handleStyle:"star";starSceneGraphRenderer:true;railWidth:2;railColor:Colors.orange;handleColor:Colors.rose;railGlowEnabled:false;handleGlowEnabled:false}
}
