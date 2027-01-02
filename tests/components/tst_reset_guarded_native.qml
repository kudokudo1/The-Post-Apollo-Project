import QtQuick
import QtTest
import "../widgets" as W
import "../widgets/cpuplus" as CPU
Item {
    id:root
    width:720;height:1200
    property string page:""
    property int diagnosticIntents:0
    property int appliedCalibration:0
    CPU.CpuPlusZramPolicyPane {
        id:zram;x:10;y:10;width:320
        visible:root.page==="zram"
        sample:({rows:[{name:"/dev/zram0",size:8388608}]})
        operationBusy:false
    }
    CPU.CpuPlusAdvancedPolicyPane {
        id:advanced;x:10;y:10;width:340;visible:root.page==="advanced"
    }
    CPU.TabletCalibrationSurface {
        id:tablet;x:10;y:10;width:680;height:600;visible:root.page==="tablet"
        targetOutput:"DISPOSABLE";baselineMatrix:[1,0,0,0,1,0]
        onAcceptRequested:root.appliedCalibration++
    }
    CPU.CpuPlusDiagnosticExecutionButton {
        id:diagnostic;x:10;y:10;width:220;height:34;visible:root.page==="diagnostic"
        phase:"RETRY";caption:"NOT VERIFIED // PREPARE";progress:0
        interactive:false;onLeftClicked:root.diagnosticIntents++
    }
    W.FinanceBankingManualStorageControls {
        id:banking;x:10;y:10;width:680;height:implicitHeight;visible:root.page==="banking"
    }
    W.FinanceHouseholdTimelinePane {
        id:timeline;x:10;y:10;width:680;visible:root.page==="timeline"
        active:visible
        startMonth:"2026-11";schedulesReady:true
        sourceRows:[{id:"p-"+"a".repeat(32),kind:"income",title:"Fixture income",monthlyCents:300000,targetCents:0,savedCents:0,deadlineMonth:""},
                    {id:"p-"+"b".repeat(32),kind:"expense",title:"Fixture bill",monthlyCents:90000,targetCents:0,savedCents:0,deadlineMonth:""}]
        scheduleRows:[{id:"p-"+"c".repeat(32),kind:"bill_due",title:"",expenseId:"p-"+"b".repeat(32),dueDay:15,date:"",amountCents:0,fundingGoalId:"",sourceMonth:""},
                      {id:"p-"+"d".repeat(32),kind:"bill_cadence",title:"",expenseId:"p-"+"b".repeat(32),dueDay:0,date:"",amountCents:0,fundingGoalId:"",sourceMonth:"",intervalMonths:3,anchorMonth:"2027-01"}]
    }
    TestCase {
        name:"GuardedResetArtwork";when:windowShown
        function click(item){verify(item&&item.visible);mouseClick(item,item.width/2,item.height/2,Qt.LeftButton)}
        function test_zram_local_preview(){
            root.page="zram";wait(30)
            zram.selectedDevice="/dev/zram0";zram.selectedSize=8388608
            zram.raw="lzo [lz4] zstd";zram.received=true;zram.exited=true;zram.exitOk=true;zram.finish()
            zram.stageAlgorithm("zstd")
            const reset=findChild(zram,"cpuplusZramReset")
            verify(reset.available&&findChild(reset,"resetOuroborosArtwork"))
            click(reset);compare(zram.targetAlgorithm,"lz4")
            zram.operationBusy=true;verify(!reset.available);click(reset)
            compare(zram.targetAlgorithm,"");compare(zram.observation,null)
        }
        function test_advanced_local_preview(){
            root.page="advanced";wait(20)
            advanced.raw="100\n10\n0\n20\n0\n500\n3000\n";advanced.received=true;advanced.exited=true;advanced.exitOk=true;advanced.finish()
            advanced.selectPreview("background");advanced.stagePreview(15);wait(30)
            const reset=findChild(advanced,"cpuplusAdvancedReset_background")
            verify(reset.available&&findChild(reset,"resetOuroborosArtwork"))
            click(reset);compare(advanced.stagedValue,10)
            advanced.stagePreview(15);advanced.status="READING";verify(!reset.available)
            click(reset);compare(advanced.stagedValue,15)
            advanced.status="OBSERVED // EXPLICIT READ"
            advanced.selectPreview("writer");verify(!reset.available&&!reset.visible)
            compare(advanced.selectedKey,"writer")
        }
        function test_tablet_restart_only_draft(){
            root.page="tablet";wait(30)
            tablet.expectedDeviceId="42";tablet.samples=[{x:.1,y:.1}];tablet.result=[1,0,0,0,1,0]
            const restart=findChild(tablet,"tabletCalibrationRestart")
            verify(restart.enabled&&findChild(restart,"resetOuroborosArtwork"))
            click(restart);compare(tablet.samples.length,0);compare(tablet.result,null)
            compare(tablet.expectedDeviceId,"42");compare(root.appliedCalibration,0)
            tablet.stable=false;tablet.samples=[{x:.2,y:.2}]
            verify(!restart.enabled);click(restart);compare(tablet.samples.length,1)
        }
        function test_diagnostic_retry_guard(){
            root.page="diagnostic";wait(20)
            verify(diagnostic.retryArtwork&&findChild(diagnostic,"resetOuroborosArtwork"))
            click(diagnostic);compare(root.diagnosticIntents,0)
            diagnostic.interactive=true;click(diagnostic);compare(root.diagnosticIntents,1)
            diagnostic.phase="PREPARE";wait(10);verify(!diagnostic.retryArtwork&&!findChild(diagnostic,"resetOuroborosArtwork"))
            diagnostic.phase="RETRY";diagnostic.width=90;wait(10);verify(!diagnostic.retryArtwork)
        }
        function test_banking_initial_read_only(){
            root.page="banking";wait(30)
            const store=findChild(banking,"fixtureBankingStore"),retry=findChild(banking,"financeBankingRetryInitialLoad")
            verify(store&&retry&&retry.visible&&findChild(retry,"resetOuroborosArtwork"))
            click(retry);compare(store.refreshCalls,1);compare(store.saveCalls,0);compare(store.clearCalls,0)
            store.sessionLoaded();wait(20);verify(banking.initialized&&!retry.visible)
            store.storeUnavailable();verify(banking.blocked&&!retry.visible)
            compare(store.refreshCalls,1);compare(store.saveCalls,0);compare(store.clearCalls,0)
        }
        function test_household_confirmation_still_two_step(){
            root.page="timeline";wait(30)
            const store=findChild(timeline,"fixturePreferenceStore"),reset=findChild(timeline,"financeHouseholdResetPreference")
            verify(store&&reset&&reset.available&&findChild(reset,"resetOuroborosArtwork"))
            click(reset);verify(timeline.armedPreferenceReset);compare(store.resetCalls,0)
            verify(!reset.resetArtworkEnabled&&reset.labelItem.visible)
            compare(reset.label,"CONFIRM RESET 100%")
            timeline.contextId="shared";verify(!timeline.armedPreferenceReset);compare(store.resetCalls,0)
            click(reset);verify(timeline.armedPreferenceReset);compare(store.resetCalls,0)
            click(reset);verify(!timeline.armedPreferenceReset);compare(store.resetCalls,1)
            compare(store.marginPercent,100);compare(store.saveCalls,0)
            verify(!reset.available);click(reset);compare(store.resetCalls,1)
        }
    }
}
