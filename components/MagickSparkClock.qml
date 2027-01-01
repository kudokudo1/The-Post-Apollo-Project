pragma Singleton
import QtQuick
import "MagickSparkPolicy.js" as Sparks

// One shared, slowly sampled cue for all actual visible Magick controls.
// No per-star/per-icon timers or animations. Closing the last consumer
// releases the tick and returns to the exact approved resting palette.
QtObject {
    id: clock
    readonly property var defaultRoles:Sparks.DEFAULT
    property var roles:defaultRoles.slice()
    property var consumers:[]
    readonly property int activeCount:consumers.length
    property int ticks:0
    property int phase:0
    property int sequence:0
    property int seed:139307
    readonly property var order:[0,5,4,6,2,8,1,11,3,7,10,9]
    readonly property int activeIndex:order[sequence%order.length]
    // One 2.574 s SC10J-period twinkle. Sample every six cursor poses,
    // never issue the cursor's actual 30fps refresh. One star only.
    readonly property var faceCurve:[1,.83,.52,.21,.10,.25,.55,.84,1,1,1,1,1]
    readonly property var haloCurve:[0,0,0,0,0,.10,.24,.45,.70,1,.68,.32,.09]
    readonly property var brightnessCurve:[0,0,0,0,0,0,0,.10,.32,.68,.44,.15,0]
    readonly property real faceOpacity:faceCurve[phase]
    readonly property real haloOpacity:haloCurve[phase]
    readonly property real brightOpacity:brightnessCurve[phase]
    readonly property bool running:ticker.running
    property Timer ticker:Timer {
        interval:198;repeat:true
        running:clock.activeCount>0
        onTriggered:clock.step()
    }
    function observe(owner) {
        if(!owner||consumers.includes(owner))return;
        consumers=consumers.concat([owner]);
    }
    function forget(owner) {
        if(!consumers.includes(owner))return;
        consumers=consumers.filter(candidate=>candidate&&candidate!==owner);
        if(!consumers.length)reset();
    }
    function reset() {
        roles=defaultRoles.slice();phase=0;sequence=0;seed=139307;
    }
    function step() {
        if(!activeCount)return false;
        ticks++;
        if(phase===12){phase=0;sequence=(sequence+1)%order.length;return true}
        phase++;
        if(phase===4){
            // Seeded deterministic per-star color selection; never repeats
            // the current hue and does not reshuffle the entire picture.
            seed=(Math.imul(seed,1664525)+1013904223)>>>0;
            const index=activeIndex,old=Sparks.ROLES.indexOf(roles[index]);
            const next=roles.slice();
            next[index]=Sparks.ROLES[(old+1+(seed%4))%Sparks.ROLES.length];
            roles=next;
        }
        return true;
    }
}
