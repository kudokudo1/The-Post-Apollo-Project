import QtQuick
import QtQuick.Window
import QtTest
import Quickshell
import qs.services.memory
import "widgets/cpuplus"

// Inert MemoryOperation owner is supplied by the existing private runner.
// No real swap, priority or kernel-policy writes can occur.
ShellRoot {
    id:root
    property int phase:0
    property int ticks:0
    property bool done:false
    readonly property bool armed:Quickshell.env("POST_APOLLO_MEMORY_UI_SMOKE")==="CI_DISPOSABLE_ONLY"
        && Quickshell.env("POST_APOLLO_MEMORY_RESET_GUARD")==="1"
    readonly property var pane:scene.item
    Component.onCompleted:if(!armed)Qt.quit()
    TestEvent{id:pointer}
    function find(item,name){
        if(!item)return null
        if(item.objectName===name)return item
        for(const c of item.children??[]){const hit=find(c,name);if(hit)return hit}
        return null
    }
    function check(ok,why){
        if(!ok){done=true;console.error("CPU_MEMORY_RESET_GUARD_FAIL",why);Qt.exit(1)}
        return ok
    }
    function click(button){return button&&button.visible&&pointer.mouseClick(button,button.width/2,button.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function reveal(button){
        const scroll=find(pane,"cpuplusMemoryScroll")
        if(!scroll||!button)return
        scroll.contentY=Math.max(0,Math.min(scroll.contentHeight-scroll.height,
            scroll.contentY+button.mapToItem(scroll,0,0).y-scroll.height/2))
    }
    Window {
        visible:root.armed;width:420;height:900
        Loader {id:scene;anchors.fill:parent;active:root.armed;sourceComponent:CpuPlusMemoryActuatorPane {}}
    }
    Timer {
        interval:150;repeat:true;running:root.armed&&!root.done
        onTriggered:{
            if(++root.ticks>50){root.check(false,"timeout phase "+root.phase);return}
            if(!pane)return
            if(root.phase===0){
                if(!pane.received||!pane.exited)return
                pane.scanMode="STOPPED"
                pane.sample={total:33554432,available:8388608,swap:25165820,free:25165820,some:0,full:0,swappiness:60,
                    rows:[{name:"/dev/zram0",size:8388608,used:0,priority:100,kind:"ZRAM"},
                    {name:"/var/lib/post-apollo-memory-swap/swapfile",size:16777212,used:0,priority:-2,kind:"OTHER SWAP"}]}
                pane.stagedGiB=24;root.phase++;return
            }
            if(root.phase===1){
                const b=root.find(pane,"cpuplusCapacityReset")
                if(!root.check(b&&b.available&&root.find(b,"resetOuroborosArtwork"),"capacity reset mounted"))return
                if(!root.check(root.click(b)&&pane.stagedGiB===16,"capacity actual reset target"))return
                pane.stagedGiB=24;MemoryOperation.busy=true
                if(!root.check(!b.available&&root.click(b)&&pane.stagedGiB===24,"busy capacity blocked"))return
                MemoryOperation.busy=false;pane.selectMenu(1);root.phase++;return
            }
            if(root.phase===2){
                const b=root.find(pane,"cpuplusPolicyReset")
                if(!b||!b.visible)return
                pane.stagePolicy(150)
                if(!root.check(b.available&&root.find(b,"resetOuroborosArtwork")&&root.click(b)&&pane.stagedSwappiness===60,"policy target reset"))return
                pane.stagedSwappiness=150;MemoryOperation.busy=true
                if(!root.check(!b.available&&root.click(b)&&pane.stagedSwappiness===150,"busy policy blocked"))return
                MemoryOperation.busy=false;pane.selectPolicySection(1);root.phase++;return
            }
            if(root.phase===3){
                pane.selectPriorityDevice("/dev/zram0");pane.stagePriority(101)
                const b=root.find(pane,"cpuplusPriorityReset")
                if(!b||!b.visible)return
                root.reveal(b);root.phase++;return
            }
            if(root.phase===4){
                const b=root.find(pane,"cpuplusPriorityReset")
                if(!root.check(b&&b.available&&root.find(b,"resetOuroborosArtwork")&&root.click(b)&&pane.stagedPriority===100,"priority reset target"))return
                pane.stagedPriority=101;MemoryOperation.busy=true
                if(!root.check(!b.available&&root.click(b)&&pane.stagedPriority===101,"busy priority blocked"))return
                MemoryOperation.busy=false;pane.selectPriorityDevice("/var/lib/post-apollo-memory-swap/swapfile")
                root.reveal(b);root.phase++;return
            }
            const b=root.find(pane,"cpuplusPriorityReset")
            if(!root.check(b&&b.available&&b.label==="SET 0"&&!root.find(b,"resetOuroborosArtwork")&&b.labelItem.visible,"SET 0 is not Reset"))return
            if(!root.check(root.click(b)&&pane.stagedPriority===0,"SET 0 preserved"))return
            if(!root.check(b.label==="RESET"&&root.find(b,"resetOuroborosArtwork")&&root.click(b)&&pane.stagedPriority===-1,"negative observed target restored"))return
            if(!root.check(MemoryOperation.requests===0,"no protected memory operation requested"))return
            root.done=true;console.info("CPU_MEMORY_RESET_GUARD_PASS");Qt.quit()
        }
    }
}
