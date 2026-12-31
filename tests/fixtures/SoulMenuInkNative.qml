import QtQuick
import QtTest
import Quickshell
import "widgets"
import "components"
ShellRoot{
 id:h
 property int step:0
 property int ticks:0
 property bool waiting:false
 property var paper:null
 property var snapshot:null
 TestEvent{id:pointer}
 SoulArtboardDraft{id:doc}
 SoulLayoutDraft{id:layout}
 SoulCanvasArchiveReader{id:archive;doc:doc}
 Window{id:w;visible:true;width:1400;height:900;color:"#14101f"
     SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:archive;editorOpen:false;artboardOpen:false;helpOpen:false;onHelpRequested:on=>work.helpOpen=on;onArtboardRequested:on=>work.artboardOpen=on;onEditorRequested:on=>work.editorOpen=on}
 }
 function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children??[]){const q=find(c,n);if(q)return q;}return null}
 function get(n){return find(work,n)}
 function check(ok,msg){if(!ok){console.error("SOUL_MENU_INK_FAIL",step,msg);waiting=true;Qt.exit(1)}return ok}
 function click(i,x,y){return !!i&&i.visible&&pointer.mouseClick(i,x??i.width/2,y??i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
 function reveal(s,i){const p=i.mapToItem(s.contentItem,0,0);s.contentY=Math.max(0,Math.min(s.contentHeight-s.height,p.y-s.height/2));}
 function cap(i,name,next){waiting=true;i.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"actual capture "+name))return;waiting=false;step=next})}
 function mark(label,text,face,glow){return label.inkLayout.pieces.some(r=>r.value.includes(text)&&Qt.colorEqual(r.face,face)&&Qt.colorEqual(r.glow,glow))}
 function word(label,letters,colors){const chars=[];for(const r of label.inkLayout.pieces)for(const value of r.value)chars.push({value,face:r.face,glow:r.glow});const at=chars.map(x=>x.value).join("").toUpperCase().indexOf(letters);return at>=0&&colors.every((c,i)=>Qt.colorEqual(chars[at+i].face,c)&&Qt.colorEqual(chars[at+i].glow,c))}
 function maskAligned(label){const m=label.inkMask,face=label.face;return !label.glowReady||(!!m&&m.glyph===face&&m.width===label.width&&m.height===label.height&&m.maskItem.leftPadding===face.leftPadding&&m.maskItem.rightPadding===face.rightPadding&&m.maskItem.baselineOffset===face.baselineOffset)}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
   if(waiting)return;if(++ticks>180){check(false,"timeout");return;}
   const v=get("soulWorkspaceViewport");if(!v)return;
   if(step===0){w.requestActivate();if(!w.active)return;if(!check(doc.spawn(300,300,64,"Menu ink native proof"),"real canvas"))return;snapshot=JSON.stringify(doc.boards);if(click(get("soulRailTool_artboard")))step++;return;}
   if(step===1){const n=get("soulCanvasCommand_new");if(!n)return;if(!check(click(n),"actual Canvas > New"))return;step++;return;}
   if(step===2){const d=get("soulCanvasNewDialog"),label=get("soulNewBasicColorLabel"),p=get("soulNewPaperColorLabel");if(!d||!label||!p||!d.settingsHydrated)return;
     if(!check(word(label,"COLOR",[Colors.red,Colors.yellow,Colors.green,Colors.cyan,Colors.magenta])&&word(p,"COLOR",[Colors.red,Colors.yellow,Colors.green,Colors.cyan,Colors.magenta])&&p.text==="Paper Color"&&p.face.documentSelectionValue===p.text&&p.leftPadding>0&&maskAligned(p),"exact reusable COLOR letters and aligned Paper checkbox padding"))return;
     paper=p;cap(p,"soul-paper-color-glow",3);return;}
   if(step===3){paper.glowEnabled=false;cap(paper,"soul-paper-color-face",4);return;}
   if(step===4){paper.glowEnabled=true;cap(get("soulCanvasNewDialog"),"soul-new-canvas-menu",401);return;}
   if(step===401){const label=get("soulNewBasicColorLabel");cap(label,"soul-basic-color-glow",5);return;}
   if(step===5){const rgb=get("soulNewColorModelSummary");if(!check(rgb.text.includes("RGB")&&word(rgb,"RGB",[Colors.red,Colors.green,Colors.blue])&&maskAligned(rgb),"actual RGB rendering caption color separation"))return;cap(rgb,"soul-rgb-glow",6);return;}
   if(step===6){const scroll=get("soulNewCanvasViewport"),state=get("soulNewTimelapseState"),record=get("soulNewRecordTimelapse");if(!record)return;reveal(scroll,state);if(!check(state.text==="OFF"&&Qt.colorEqual(state.color,Colors.red)&&Qt.colorEqual(state.resolvedHalo,Colors.red),"actual initial OFF red"))return;cap(state,"soul-timelapse-off",7);return;}
   if(step===7){const record=get("soulNewRecordTimelapse");if(!check(click(record,record.width/2,record.height*.18),"actual timelapse rocker top"))return;step++;return;}
   if(step===8){const d=get("soulCanvasNewDialog"),state=get("soulNewTimelapseState");if(!check(d.recordTimelapse&&state.text==="ON"&&Qt.colorEqual(state.color,Colors.green)&&Qt.colorEqual(state.resolvedHalo,Colors.green),"actual draft ON green"))return;cap(state,"soul-timelapse-on",9);return;}
   if(step===9){const record=get("soulNewRecordTimelapse");if(!check(click(record,record.width/2,record.height*.82),"actual rocker bottom"))return;step++;return;}
   if(step===10){const d=get("soulCanvasNewDialog"),scroll=get("soulNewCanvasViewport"),combo=get("soulNewColorExpression"),p=get("soulNewPaperEnabled");if(!check(!d.recordTimelapse,"OFF committed to draft"))return;reveal(scroll,p);if(!check(click(p,p.width*.8,p.height/2)&&d.paperEnabled,"label click still actual checkbox"))return;reveal(scroll,combo);step++;return;}
   if(step===11){const combo=get("soulNewColorExpression");if(!check(click(combo)&&combo.popup.visible,"actual color expression dropdown"))return;step++;return;}
   if(step===12){const combo=get("soulNewColorExpression"),option=find(combo.popup.contentItem,"soulNewColorExpressionOption_1");if(!option)return;const label=find(option,"soulComboSemanticInk");if(!check(label&&word(label,"CMYK",[Colors.cyan,Colors.magenta,Colors.yellow,Colors.white]),"CMYK actual dropdown glyphs"))return;cap(label,"soul-cmyk-choice-glow",13);return;}
   if(step===13){const combo=get("soulNewColorExpression"),option=find(combo.popup.contentItem,"soulNewColorExpressionOption_1");if(!check(click(option),"actual CMYK selection"))return;step++;return;}
   if(step===14){const d=get("soulCanvasNewDialog"),label=get("soulNewColorModelSummary");if(!check(d.colorExpression==="CMYK"&&word(label,"CMYK",[Colors.cyan,Colors.magenta,Colors.yellow,Colors.white]),"actual CMYK caption"))return;cap(label,"soul-cmyk-summary-glow",15);return;}
   if(step===15){if(!check(click(get("soulNewCancel"))&&JSON.stringify(doc.boards)===snapshot,"Cancel preserves artwork"))return;click(get("soulArtboardControlsClose"));if(click(get("soulRailTool_view")))step++;return;}
   if(step===16){const zoom=get("soulView_zoom"),plus=get("soulView_zoomIn");if(!zoom||!plus)return;if(!check(mark(zoom.labelFaceItem,"%",Colors.white,Colors.cyan)&&mark(plus.hintFaceItem,"+",Colors.white,Colors.orange)&&plus.hintFaceItem.text==="Ctrl++"&&maskAligned(plus.hintFaceItem),"actual View white percent and plus, contextual cyan/orange halo"))return;cap(plus,"soul-view-hint-glow",17);return;}
   if(step===17){if(!check(click(get("soulViewBack"))&&click(get("soulRailTool_settings")),"actual View close and Settings"))return;step++;return;}
   if(step===18){const label=get("soulLayoutRailExtentLabel");if(!label)return;if(!check(mark(label,"px",Colors.white,Colors.cyan),"actual Settings unit white, cyan contextual halo"))return;cap(label,"soul-settings-px-glow",19);return;}
   if(step===19){if(!check(click(get("soulLayoutDone"))&&click(get("soulRailTool_help")),"actual Settings close and Help"))return;step++;return;}
   if(step===20){const title=get("soulHelpHeading");if(!title)return;if(!check(mark(title,"//",Colors.white,Colors.orange)&&title.text==="Inferno’s Soul // Apollo Engine // HELP"&&maskAligned(title),"actual header raw exact, white slash/context halo"))return;cap(title,"soul-help-heading-glow",21);return;}
   if(step===21){if(!check(click(get("soulHelpBack"))&&JSON.stringify(doc.boards)===snapshot,"no authored document mutation"))return;console.info("SOUL_MENU_INK_PASS");Qt.quit();}
 }}
}
