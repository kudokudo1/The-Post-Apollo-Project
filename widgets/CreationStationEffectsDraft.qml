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
    readonly property var exportRecipe:recipe.version===3&&synchronizedClock?
        Object.assign({},recipe,{motion:{recipe:Recipe.clone(animationClock.recipe),origin:Recipe.clone(animationClock.factoryOrigin)}}):recipe
    readonly property bool dirty:Recipe.fingerprint(exportRecipe)!==baseline||displayName!==sourceName
    readonly property var currentDocument:Recipe.valid(exportRecipe)?{kind:"hologram-effects",version:1,id:"effects-draft",revision:0,recipe:Recipe.clone(exportRecipe)}:null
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
    function layer(id){return Recipe.layer(recipe,id);}
    readonly property bool distortionActive:sample?.distortion===true
    readonly property bool wearVisible:sample?.wear??recipe.wear.enabled
    readonly property var distortionRecipe:recipe.version===3?{
        kind:recipe.distortion.kind,easing:recipe.distortion.easing,strength:recipe.distortion.strength,frequency:recipe.distortion.frequency,
        centerX:recipe.distortion.centerX,centerY:recipe.distortion.centerY,durationMs:recipe.distortion.durationMs}:null
    readonly property real distortionElapsed:recipe.version===3?Math.max(0,previewTime-recipe.distortion.startMs):0
    readonly property var lightSource:recipe.version===3&&sample?.light>0?{
        kind:recipe.light.kind,color:recipe.light.color,azimuth:recipe.light.azimuth,elevation:recipe.light.elevation,
        intensity:Math.round(recipe.light.intensity*sample.light),distance:recipe.light.distance}:null
    function loadManifest(){
        if(dirty||playing||!animationClock||animationClock.dirty||animationClock.playing){
            notice="FINISH CURRENT MOTION / EFFECTS BEFORE STARTER";return false;
        }
        const next=Recipe.manifest();if(!next||!animationClock.loadStarter("manifest"))return false;
        retire();linked=true;recipe=next;if(selectedEffect!=="distortion")selectedEffect="glow";timeMs=0;lastPreviewTime=0;
        sourceRef=null;sourceName="Manifest FX copy";displayName=sourceName;catalogTarget="manifest-fx";
        baseline=Recipe.fingerprint(exportRecipe);notice="EDITABLE MANIFEST // SHARED CLOCK // ARM SOUND EXPLICITLY";editHistory.clearAll();return true;
    }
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
    function edit(id,key,value){const next=Recipe.edit(exportRecipe,id,key,value);if(!next){notice="EDIT REFUSED // BOUNDS OR FACE-SOURCE OVERLAP";return false;}if(next.version===3&&synchronizedClock&&Recipe.duration(next)>animationClock.recipe.durationMs){notice="EXTEND ANIMATION OR USE LOCAL CLOCK";return false;}endHistoryGesture();const before=editHistory.snap();pause();cuePlayed=false;recipe=next;timeMs=Math.min(timeMs,durationMs);editHistory.record(before);return true;}
    function pause(){transport.stop();if(synchronizedClock)animationClock.pause();}
    function setLinked(value){pause();if(value&&(!animationClock||recipe.version===3&&Recipe.duration(recipe)>animationClock.recipe.durationMs)){notice="EXTEND ANIMATION BEFORE LINKING";return false;}if(!value&&recipe.version===3)recipe=Object.assign({},recipe,{motion:null});linked=value;return true;}
    function scrub(ms){if(!Number.isFinite(ms))return false;pause();cuePlayed=false;if(synchronizedClock)return animationClock.scrub(1000*Math.max(0,Math.min(durationMs,ms))/durationMs);timeMs=Math.max(0,Math.min(durationMs,ms));return true;}
    function play(){if(playing){pause();return true;}if(previewTime>=durationMs){cuePlayed=false;if(synchronizedClock)animationClock.scrub(0);else timeMs=0;}emitInitialCue();if(synchronizedClock)return animationClock.play();transport.from=timeMs;transport.to=durationMs;transport.duration=Math.max(1,Math.round(durationMs-timeMs));transport.start();return true;}
    function reset(){endHistoryGesture();const before=editHistory.snap();retire();recipe=Recipe.initial();timeMs=0;if(selectedEffect!=="distortion")selectedEffect="glow";editHistory.record(before);}
    function newDraft(){reset();linked=false;sourceRef=null;sourceName="New Effects";displayName=sourceName;catalogTarget="effects-studio";baseline=Recipe.fingerprint(recipe);notice="NEW EFFECTS // LOCAL";editHistory.clearAll();return true;}
    function snapshotToken(){return Recipe.fingerprint({document:currentDocument,source:sourceRef,name:displayName,target:catalogTarget});}
    function loadAsset(entry,action){
        if(dirty&&action!=="discard-load"){notice="UNSAVED EFFECTS // LOAD REFUSED";return false;}
        if(!Recipe.admitted(entry)){notice="INVALID EFFECT RECEIPT";return false;}
        const incoming=entry.document.recipe;
        if(incoming.version===3&&incoming.motion&&(!animationClock||!animationClock.loadCompositionMotion(incoming.motion,false))){
            notice="FINISH CURRENT MOTION BEFORE COMPOSITION LOAD";return false;
        }
        retire();linked=!!incoming.motion;recipe=Recipe.clone(incoming);sourceRef=Recipe.clone(entry.ref);sourceName=entry.name;displayName=sourceName;
        baseline=Recipe.fingerprint(exportRecipe);catalogTarget="effects-asset:"+entry.ref.id;if(selectedEffect!=="distortion")selectedEffect="glow";timeMs=0;notice="LOADED // R"+entry.ref.revision;editHistory.clearAll();return true;
    }
    function acceptArchived(result,submitted){
        if(!result?.published||!result.document||submitted?.domain!==domain||result.published.domain!==domain)return false;
        if(Recipe.fingerprint(currentDocument)!==Recipe.fingerprint(submitted.draft)||Recipe.fingerprint(sourceRef)!==Recipe.fingerprint(submitted.sourceRef)||displayName!==submitted.displayName){notice="SAVED EARLIER DRAFT // REFRESH";return false;}
        const entry={name:result.displayName,ref:result.published,document:result.document};
        if(!Recipe.admitted(entry)||Recipe.fingerprint(Object.assign({},result.document,{id:"effects-draft",revision:0}))!==Recipe.fingerprint(currentDocument))return false;
        sourceRef=Recipe.clone(result.published);sourceName=result.displayName;displayName=sourceName;
        recipe=Recipe.clone(result.document.recipe);baseline=Recipe.fingerprint(exportRecipe);catalogTarget="effects-asset:"+sourceRef.id;notice="SAVED // R"+sourceRef.revision;editHistory.clearAll();return true;
    }
}

