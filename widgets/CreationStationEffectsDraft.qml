import QtQuick
import "CreationStationEffectsRecipe.js" as Recipe

QtObject {
    id:d
    objectName:"creationStationEffectsDraft"
    property var recipe:Recipe.initial()
    property QtObject editHistory:CreationStationEditHistory {
        capture:()=>({recipe:d.recipe,name:d.displayName})
        restore:value=>d.restoreAuthoring(value)
        fingerprint:value=>Recipe.fingerprint(value)
    }
    readonly property bool canUndoEdit:editHistory.canUndo
    readonly property bool canRedoEdit:editHistory.canRedo
    function beginHistoryGesture(){return editHistory.begin();}
    function endHistoryGesture(){return editHistory.end();}
    function undoEdit(){return editHistory.traverse(false);}
    function redoEdit(){return editHistory.traverse(true);}
    function rename(value){
        if(typeof value!=="string"||value.length>96)return false;
        if(editHistory.gesture===null)beginHistoryGesture();displayName=value;return true;
    }
    function restoreAuthoring(value){
        if(!value||!Recipe.valid(value.recipe)||typeof value.name!=="string")return false;
        retire();recipe=Recipe.clone(value.recipe);displayName=value.name;timeMs=Math.min(timeMs,durationMs);
        notice="LOCAL DRAFT // NO EVENT ASSIGNMENT";return true;
    }
    readonly property var limits:Recipe.limits
    property var sourceRef:null
    property string sourceName:"New Effects"
    property string displayName:sourceName
    property string catalogTarget:"effects-studio"
    property string baseline:Recipe.fingerprint(Recipe.initial())
    readonly property string domain:"authoring-effects"
    readonly property bool dirty:Recipe.fingerprint(recipe)!==baseline||displayName!==sourceName
    readonly property var currentDocument:Recipe.valid(recipe)?{kind:"hologram-effects",version:1,id:"effects-draft",revision:0,recipe:Recipe.clone(recipe)}:null
    property string notice:"LOCAL DRAFT // NO EVENT ASSIGNMENT"
    property string selectedEffect:"glow"
    property real timeMs:0
    property var animationClock:null
    property bool linked:false
    readonly property bool synchronizedClock:linked&&!!animationClock
    readonly property int durationMs:synchronizedClock?animationClock.recipe.durationMs:Recipe.duration(recipe)
    readonly property real previewTime:synchronizedClock?animationClock.elapsedMs:timeMs
    readonly property bool playing:synchronizedClock?animationClock.playing:transport.running
    readonly property var sample:Recipe.sample(recipe,previewTime)
    readonly property int wearStep:Recipe.wearStep(recipe,previewTime)
    property bool soundArmed:false
    property bool cuePlayed:false
    property real lastPreviewTime:0
    signal soundCue(string tone)
    onPreviewTimeChanged:{
        const prior=lastPreviewTime;lastPreviewTime=previewTime;
        if(playing&&soundArmed&&!cuePlayed&&Recipe.cueCrossed(recipe,prior,previewTime)){cuePlayed=true;soundCue(recipe.sound.tone);}
    }
    function emitInitialCue(){if(soundArmed&&!cuePlayed&&recipe.sound.enabled&&recipe.sound.atMs===previewTime){cuePlayed=true;soundCue(recipe.sound.tone);}}
    function setSoundArmed(value){soundArmed=value;return true;}
    function retire(){pause();soundArmed=false;cuePlayed=false;}
    property NumberAnimation transport:NumberAnimation {
        target:d;property:"timeMs";easing.type:Easing.Linear
    }
    function select(id){if(!Object.prototype.hasOwnProperty.call(limits,id))return false;selectedEffect=id;return true;}
    function edit(id,key,value){const next=Recipe.edit(recipe,id,key,value);if(!next)return false;endHistoryGesture();const before=editHistory.snap();pause();cuePlayed=false;recipe=next;timeMs=Math.min(timeMs,durationMs);editHistory.record(before);return true;}
    function pause(){transport.stop();if(synchronizedClock)animationClock.pause();}
    function setLinked(value){pause();if(value&&!animationClock)return false;linked=value;return true;}
    function scrub(ms){if(!Number.isFinite(ms))return false;pause();cuePlayed=false;if(synchronizedClock)return animationClock.scrub(1000*Math.max(0,Math.min(durationMs,ms))/durationMs);timeMs=Math.max(0,Math.min(durationMs,ms));return true;}
    function play(){if(playing){pause();return true;}if(previewTime>=durationMs){cuePlayed=false;if(synchronizedClock)animationClock.scrub(0);else timeMs=0;}emitInitialCue();if(synchronizedClock)return animationClock.play();transport.from=timeMs;transport.to=durationMs;transport.duration=Math.max(1,Math.round(durationMs-timeMs));transport.start();return true;}
    function reset(){endHistoryGesture();const before=editHistory.snap();retire();recipe=Recipe.initial();timeMs=0;selectedEffect="glow";editHistory.record(before);}
    function newDraft(){reset();linked=false;sourceRef=null;sourceName="New Effects";displayName=sourceName;catalogTarget="effects-studio";baseline=Recipe.fingerprint(recipe);notice="NEW EFFECTS // LOCAL";editHistory.clearAll();return true;}
    function snapshotToken(){return Recipe.fingerprint({document:currentDocument,source:sourceRef,name:displayName,target:catalogTarget});}
    function loadAsset(entry,action){
        if(dirty&&action!=="discard-load"){notice="UNSAVED EFFECTS // LOAD REFUSED";return false;}
        if(!Recipe.admitted(entry)){notice="INVALID EFFECT RECEIPT";return false;}
        retire();linked=false;recipe=Recipe.clone(entry.document.recipe);sourceRef=Recipe.clone(entry.ref);sourceName=entry.name;displayName=sourceName;
        baseline=Recipe.fingerprint(recipe);catalogTarget="effects-asset:"+entry.ref.id;selectedEffect="glow";timeMs=0;notice="LOADED // R"+entry.ref.revision;editHistory.clearAll();return true;
    }
    function acceptArchived(result,submitted){
        if(!result?.published||!result.document||submitted?.domain!==domain||result.published.domain!==domain)return false;
        if(Recipe.fingerprint(currentDocument)!==Recipe.fingerprint(submitted.draft)||Recipe.fingerprint(sourceRef)!==Recipe.fingerprint(submitted.sourceRef)||displayName!==submitted.displayName){notice="SAVED EARLIER DRAFT // REFRESH";return false;}
        const entry={name:result.displayName,ref:result.published,document:result.document};
        if(!Recipe.admitted(entry)||Recipe.fingerprint(Object.assign({},result.document,{id:"effects-draft",revision:0}))!==Recipe.fingerprint(currentDocument))return false;
        sourceRef=Recipe.clone(result.published);sourceName=result.displayName;displayName=sourceName;
        baseline=Recipe.fingerprint(recipe);catalogTarget="effects-asset:"+sourceRef.id;notice="SAVED // R"+sourceRef.revision;editHistory.clearAll();return true;
    }
}
