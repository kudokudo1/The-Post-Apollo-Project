import QtQuick
import "CreationStationEffectsRecipe.js" as Recipe

QtObject {
    id:d
    objectName:"creationStationEffectsDraft"
    property var recipe:Recipe.initial()
    readonly property var limits:Recipe.limits
    readonly property bool dirty:JSON.stringify(recipe)!==JSON.stringify(Recipe.initial())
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
    function edit(id,key,value){const next=Recipe.edit(recipe,id,key,value);if(!next)return false;pause();cuePlayed=false;recipe=next;timeMs=Math.min(timeMs,durationMs);return true;}
    function pause(){transport.stop();if(synchronizedClock)animationClock.pause();}
    function setLinked(value){pause();if(value&&!animationClock)return false;linked=value;return true;}
    function scrub(ms){if(!Number.isFinite(ms))return false;pause();cuePlayed=false;if(synchronizedClock)return animationClock.scrub(1000*Math.max(0,Math.min(durationMs,ms))/durationMs);timeMs=Math.max(0,Math.min(durationMs,ms));return true;}
    function play(){if(playing){pause();return true;}if(previewTime>=durationMs){cuePlayed=false;if(synchronizedClock)animationClock.scrub(0);else timeMs=0;}emitInitialCue();if(synchronizedClock)return animationClock.play();transport.from=timeMs;transport.to=durationMs;transport.duration=Math.max(1,Math.round(durationMs-timeMs));transport.start();return true;}
    function reset(){retire();recipe=Recipe.initial();timeMs=0;selectedEffect="glow";}
}
