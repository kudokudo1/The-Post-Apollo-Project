const assert=require('node:assert/strict');
const fs=require('node:fs');
const path=require('node:path');
const root=path.resolve(__dirname,'../..');
const read=name=>fs.readFileSync(path.join(root,'widgets',name+'.qml'),'utf8');
assert.match(read('SoulCancelButton'),/CancelButton\s*\{/);
const button=fs.readFileSync(path.join(root,'components','CancelButton.qml'),'utf8');
assert.match(button,/ActionButton\s*\{/);
assert.match(button,/accentColor:\s*cancelActive\s*\?\s*Colors.red\s*:\s*Colors.cyan/);
assert.match(button,/redDismissPress:\s*cancelActive/);
assert.match(button,/acceptedButtons:\s*Qt.LeftButton/);
assert.doesNotMatch(button,/\b(?:idleFillColor|hoverFillColor|idleForegroundColor|hoverForegroundColor|normalFace|contentGlowEnabled):/);
const art=fs.readFileSync(path.join(root,"components","CancelActionContent.qml"),"utf8");
assert.match(art,/MediaTransportGlyph\s*\{[\s\S]*?symbol:"stop"/);
const controls={
  SoulHalftoneDialog:['soulHalftoneCancel','root.close()'],
  SoulToolGroupPane:['soulTransformCancel','root.doc.cancelTransform()'],
  SoulAdjustmentDialog:['soulAdjustmentCancel','root.close()'],
  SoulPaneFourModeOne:['soulColorSetCancel','root.closeConfirmation()'],
  SoulCanvasNewDialog:['soulNewCancel','root.canceled()'],
  SoulCanvasExportDialog:['soulExportCancel','root.exporter.cancel()'],
  SoulLayerDeleteDialog:['soulCancelDeleteLayer','dialog.close()'],
  SoulShortcutEditor:['soulHotkeyCancel','editor.cancelCapture()'],
  SoulLayerStyleDialog:['soulLayerStyleCancel','root.close()'],
  SoulInlineTextEditor:['soulInlineTextCancel','root.cancelRequested()'],
  SoulLayerPropertiesDialog:['soulLayerPropertiesCancel','panel.close()'],
  SoulTimelapseVideoDialog:['soulTimelapseVideoCancel','root.video.cancel()'],
};
function check(file,id,action){
  const source=read(file),idx=source.indexOf(`objectName:"${id}"`);
  assert.ok(idx>=0,`${id} exists`);
  const prior=source.slice(Math.max(0,idx-100),idx);
  assert.match(prior,/SoulCancelButton\s*\{[^{}]*$/);
  assert.ok(source.slice(idx,idx+900).includes(action),`${id} keeps actual cancel owner`);
}
for(const [file,[id,action]] of Object.entries(controls))check(file,id,action);
check('SoulCanvasNewDialog','soulNewPaperCancel','colorPopup.close()');
check('SoulDesktopEyedropper','soulDesktopEyedropperPick','session.cancel()');
assert.match(read('SoulDesktopEyedropper'),/cancelActive:session.picking/);
console.log('SOUL_CANCEL_RED_SOURCE_PASS 14 actual controls; no duplicate red recipe');
