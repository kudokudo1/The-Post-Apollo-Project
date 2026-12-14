"""ForestW P2C read-only hardware screen, strict source/snapshot tests.

Native P2C and Ollama are NOT invoked. All input is disposable fake JSON;
host memory and GPU values are diagnostic hints, never execution authority.
"""
from pathlib import Path
import shutil
import subprocess
import textwrap
import unittest

ROOT = Path(__file__).resolve().parents[2]


class ForestHardwareViewP2CTests(unittest.TestCase):
    def test_popup_navigation_does_not_change_live_or_enable_inference(self):
        view = (ROOT / "widgets/ForestW.qml").read_text() + "\n" + (ROOT / "widgets/ForestModelWorkspace.qml").read_text()
        ui = (ROOT / "widgets/ForestHardwareCapacityView.qml").read_text()
        adapter = (ROOT / "services/forest/ForestCapacityAdapter.qml").read_text()
        self.assertIn("property bool diagnosticsOpen: false", view)
        self.assertIn("DiagnosticsDockButton {", view)
        self.assertIn("id: forestDiagnosticsButton", view)
        self.assertIn("onToggleRequested: root.diagnosticsOpen = !root.diagnosticsOpen", view)
        model_menu = (ROOT / "widgets/ForestModelMenu.qml").read_text()
        diagnostics = (ROOT / "widgets/ForestDiagnosticsMenu.qml").read_text()
        self.assertIn('property string heading: "FOREST // MODELS"', model_menu)
        self.assertNotIn("hardwareViewOpen", view)
        self.assertNotIn("hardwareViewButton", view)
        self.assertIn('height: modelPopup.height >= 340 ? 48 : 0', view)
        self.assertIn('id: forestDiagnosticsPopup', view)
        self.assertIn('visible: root.diagnosticsOpen', view)
        self.assertIn('anchors.top: diagnosticsStatus.bottom', diagnostics)
        self.assertIn('anchors.bottom: popupFoot.top', view)
        self.assertIn('width: Math.max(0, Math.min(390, chatPane.x + modelPopup.x - 20))', view)
        self.assertIn('onCloseRequested: root.diagnosticsOpen = false', view)
        self.assertIn('diagnosticsOpen = false;', view)
        self.assertEqual(view.count("ForestDiagnosticsMenu {"), 1)
        self.assertEqual(diagnostics.count("ForestHardwareCapacityView {"), 1)
        self.assertIn("checkEnabled: menu.checkEnabled && menu.visible", diagnostics)
        self.assertNotIn("diagnosticsOpen", view[view.index("onModelPopupOpenChanged:"):view.index("onMenuOpenChanged:")])
        self.assertIn("else if (root.diagnosticsOpen)", view)
        self.assertIn('id: capacityView', diagnostics)
        self.assertIn('if (!visible || !checkEnabled) return false;', ui)
        self.assertEqual(view.count("ForestResidencyAdapter {"), 1)
        self.assertIn('root.selectedModelLoadState === "LOADED" ? "LOAD"', view)
        self.assertIn('modelResidency.models, modelName', view)
        self.assertIn("readonly property bool chatHostTrusted: false", view)
        self.assertIn("readonly property bool voiceHostTrusted: false", view)
        self.assertIn("readonly property var activeChatSessions: []", view)
        self.assertEqual(ui.count("ForestCapacityAdapter {"), 1)
        self.assertIn('onClicked: hardware.checkNow()', ui)
        self.assertIn('capacity.data.gpuCards', ui)
        self.assertIn('HEADROOM EST', ui)
        self.assertIn('NOT ALLOCATABLE PROOF', ui)
        self.assertIn('NO VERIFIED OLLAMA GPU MAPPING OR C5 PERMIT', ui)
        self.assertIn('NO BENCHMARK / NO INFERENCE', ui)
        self.assertIn("contentHeight: reportColumn.height", ui)
        self.assertIn("boundsBehavior: Flickable.StopAtBounds", ui)
        self.assertIn("running: false", adapter)
        self.assertIn('Quickshell.shellPath("scripts/forest/performance_capacity_p2c.py")', adapter)
        self.assertIn('"inspect"', adapter)
        self.assertIn('argv.push("--model", wanted);', adapter)
        self.assertIn('selectedModelName: modelPopup.owner.selectedLocalModel', view)
        self.assertEqual(adapter.count("Process {"), 1)
        for forbidden in (
            "repeat: true", "onTriggered: capacity.inspectCapacity",
            "Component.onCompleted: inspectCapacity",
            "onVisibleChanged: inspectCapacity", "execDetached",
            '"/api/chat"', "modelResidency.scanResidency()",
            "localInventory.scanModels()",
        ):
            self.assertNotIn(forbidden, adapter + "\n" + ui)
        self.assertNotIn("modelResidency.status = capacityView", view)
        self.assertNotIn("chatHostTrusted: true", view)
        self.assertNotIn("voiceHostTrusted: true", view)

    def test_context_observation_ui_is_explicit_and_historical(self):
        ui=(ROOT/"widgets/ForestHardwareCapacityView.qml").read_text()
        adapter=(ROOT/"services/forest/ForestCapacityAdapter.qml").read_text()
        self.assertIn("currentModelObservation && !capacity.scanning",ui)
        self.assertIn("CapacityPolicy.holdMemoryObservation(capacity.status, selectedModelName,",ui)
        self.assertIn("capacity.data, capacity.observationSequence, capacity.lastObservedLocalTime",ui)
        self.assertIn('model: ["HOLD A", "HOLD B", "CLEAR"]',ui)
        self.assertIn("onSelectedModelNameChanged: clearObservations()",ui)
        self.assertIn("HISTORICAL COUNTERS ONLY // NO PEAK OR MINIMUM REQUIREMENT",ui)
        self.assertIn("MODEL MEMORY REQUIREMENTS UNCALIBRATED // BENCHMARK HOLD",ui)
        self.assertIn("observationSequence += 1;",adapter)
        self.assertEqual(adapter.count("Process {"),1)
        self.assertEqual(ui.count("ForestCapacityAdapter {"),1)
        self.assertNotIn("Process {",ui)
        self.assertNotIn("Timer {",ui)

    @unittest.skipUnless(shutil.which("node"), "Node.js unavailable")
    def test_hold_actual_p2c_context_observations(self):
        import json
        import test_performance_capacity_p2c as fixture
        cls=fixture.CapacityP2CTests
        cls.setUpClass()
        case=cls("test_selected_resident_reports_used_not_free_vram")
        reports=[]
        try:
            case.setUp()
            for context,total,vram in [(2048,1048576,524288),
                                       (4096,2097152,1048576),
                                       (None,2097152,None)]:
                row={"name":fixture.MODEL,"size":total}
                if context is not None:
                    row["context_length"]=context
                if vram is not None:
                    row["size_vram"]=vram
                fixture.Handler.resident=[row]
                reports.append(case.inspect(model=fixture.MODEL))
            fixture.Handler.resident=[]
            reports.append(case.inspect(model=fixture.MODEL))
            self.assertEqual(fixture.Handler.post_count,0)
            self.assertEqual(len(fixture.Handler.calls),12)
        finally:
            case.doCleanups()
            cls.tearDownClass()
        js=r"""
const fs=require("fs"),vm=require("vm"),assert=require("assert");
const p=vm.createContext({});
vm.runInContext(fs.readFileSync(process.argv[1],"utf8"),p);
const reports=JSON.parse(process.argv[2]),model=process.argv[3];
const parsed=reports.map(r=>p.parseSnapshot(JSON.stringify(r),model));
for(const result of parsed) assert.strictEqual(result.valid,true);
const hold=(r,seq)=>p.holdMemoryObservation(r.status,model,r.data,seq,"06:05:00");
const a=hold(parsed[0],1),b=hold(parsed[1],2),unknown=hold(parsed[2],3);
assert.strictEqual(a.contextTokens,2048);
assert.strictEqual(b.contextTokens,4096);
assert.strictEqual(a.residentBytes,1048576);
assert.strictEqual(b.residentBytes,2097152);
assert.strictEqual(a.vramBytes,524288);
assert.strictEqual(unknown.contextTokens,null);
assert.strictEqual(unknown.vramBytes,null);
assert.strictEqual(hold(parsed[3],4),null);
assert.strictEqual(p.memoryObservationLabel(a.residentBytes),"1.00 MiB");
assert.strictEqual(p.memoryObservationLabel(unknown.vramBytes),"?");
assert.strictEqual(p.observationComparison(a,b),"DIFFERENT REPORTED CONTEXTS // WORKLOAD EQUIVALENCE UNKNOWN");
assert.strictEqual(p.observationComparison(a,a),"SAME CHECK // CHECK AGAIN FOR ANOTHER OBSERVATION");
assert.strictEqual(p.observationComparison(a,{...a,sequence:2}),"SAME REPORTED CONTEXT // NOT A CONTEXT-SIZE TRIAL");
assert.strictEqual(p.observationComparison(a,unknown),"CONTEXT UNKNOWN // NO CONTEXT COMPARISON");
assert.strictEqual(p.observationComparison(a,{...b,version:"1.0"}),"DIFFERENT MODEL OR OLLAMA VERSION // NOT COMPARABLE");
assert.strictEqual(p.observationComparison(a,{...b,model:"other:model"}),"DIFFERENT MODEL OR OLLAMA VERSION // NOT COMPARABLE");
for(const status of ["STALE","CHECKING","NOT_CHECKED","UNAVAILABLE"])
 assert.strictEqual(p.holdMemoryObservation(status,model,parsed[0].data,1,"06:05:00"),null);
assert.strictEqual(p.holdMemoryObservation("OBSERVED","other:model",parsed[0].data,1,"06:05:00"),null);
assert.strictEqual(p.holdMemoryObservation("OBSERVED",model,parsed[0].data,0,"06:05:00"),null);
assert.strictEqual(p.holdMemoryObservation("OBSERVED",model,parsed[0].data,1,"bad"),null);
parsed[0].data.model.contextTokens=8192;
assert.strictEqual(a.contextTokens,2048);
"""
        proc=subprocess.run(["node","-e",js,str(ROOT/"services/forest/ForestCapacityPolicy.js"),
                             json.dumps(reports),fixture.MODEL],
                            capture_output=True,text=True,check=False)
        self.assertEqual(proc.returncode,0,proc.stderr)

    def test_memory_placement_does_not_claim_compute_placement(self):
        ui=(ROOT/"widgets/ForestHardwareCapacityView.qml").read_text()
        self.assertIn("memoryPlacement: currentModelObservation",ui)
        self.assertIn("capacity.data.model.placement",ui)
        self.assertIn("MODEL MEMORY // REPORTED VRAM SHARE",ui)
        self.assertIn("CPU/GPU EXECUTION SHARE // UNKNOWN",ui)
        self.assertIn("NOT GPU UTILIZATION OR HOST RAM SHARE",ui)
        self.assertIn("visible: hardware.memoryPlacement.share !== null",ui)
        self.assertIn("capacity.status === \"OBSERVED\"",ui)
        self.assertIn("capacity.requestedModel === selectedModelName",ui)
        self.assertEqual(ui.count("ForestCapacityAdapter {"),1)

    @unittest.skipUnless(shutil.which("node"), "Node.js unavailable")
    def test_actual_p2c_producer_memory_relationship(self):
        import json
        import test_performance_capacity_p2c as fixture
        cls=fixture.CapacityP2CTests
        cls.setUpClass()
        case=cls("test_selected_resident_reports_used_not_free_vram")
        reports=[]
        try:
            case.setUp()
            for total,vram in [(1000,0),(1000,250),(1000,1000),(1000,None),
                               (1000,1001),(0,0),(10000,1),(10000,9999)]:
                row={"name":fixture.MODEL,"size":total,"context_length":2048}
                if vram is not None:
                    row["size_vram"]=vram
                fixture.Handler.resident=[row]
                reports.append(case.inspect(model=fixture.MODEL))
            fixture.Handler.resident=[]
            reports.append(case.inspect(model=fixture.MODEL))
            reports.append(case.inspect())
            self.assertEqual(fixture.Handler.post_count,0)
            self.assertEqual(len(fixture.Handler.calls),30)
        finally:
            case.doCleanups()
            cls.tearDownClass()
        js=r"""
const fs=require("fs"),vm=require("vm"),assert=require("assert");
const p=vm.createContext({});
vm.runInContext(fs.readFileSync(process.argv[1],"utf8"),p);
const reports=JSON.parse(process.argv[2]),model=process.argv[3];
const expected=[
 ["ZERO_VRAM_REPORTED",0,"0%"],
 ["PARTIAL_REPORTED_SHARE",0.25,"25.0%"],
 ["EQUAL_COUNTERS",1,"100%"],
 ["UNKNOWN",null,"?"],
 ["UNKNOWN",null,"?"],
 ["UNKNOWN",null,"?"],
 ["PARTIAL_REPORTED_SHARE",0.0001,"<0.1%"],
 ["PARTIAL_REPORTED_SHARE",0.9999,">99.9%"],
 ["NOT_RESIDENT",null,"?"],
 ["UNKNOWN",null,"?"]
];
for(let i=0;i<reports.length;i++){
 const observed=p.parseSnapshot(JSON.stringify(reports[i]),i===9?"":model);
 assert.strictEqual(observed.valid,true,i);
 assert.strictEqual(observed.authority,false);
 const m=observed.data.model.placement;
 assert.strictEqual(m.state,expected[i][0],i);
 assert.strictEqual(m.share,expected[i][1],i);
 assert.strictEqual(m.label,expected[i][2],i);
}
const wrong=p.parseSnapshot(JSON.stringify(reports[1]),"other:model");
assert.strictEqual(wrong.valid,false);
assert.strictEqual(wrong.data.model.placement.share,null);
assert.strictEqual(p.beginScan(model).data.model.placement.share,null);
const raw=JSON.stringify(reports[1]);
let scan=p.beginScan(model);
scan=p.captureStdout(scan,raw);
assert.strictEqual(scan.data.model.placement.share,null);
scan=p.captureStderr(scan,"");
assert.strictEqual(scan.data.model.placement.share,null);
scan=p.captureExit(scan,0,0);
assert.strictEqual(scan.data.model.placement.share,0.25);
"""
        proc=subprocess.run(["node","-e",js,str(ROOT/"services/forest/ForestCapacityPolicy.js"),
                             json.dumps(reports),fixture.MODEL],
                            capture_output=True,text=True,check=False)
        self.assertEqual(proc.returncode,0,proc.stderr)

    @unittest.skipUnless(shutil.which("node"), "Node.js unavailable")
    def test_p2c_validation_and_exit_barrier(self):
        js = textwrap.dedent(r"""
            const assert=require("assert"),fs=require("fs"),vm=require("vm");
            const ctx=vm.createContext({});
            vm.runInContext(fs.readFileSync(process.argv[1],"utf8"),ctx);
            const p=ctx;
            const card=()=>({
                card:"card0",vram_total_bytes_reported:4294967296,
                vram_used_bytes_reported:3221225472,
                vram_headroom_bytes_estimated:1073741824,
                measurement_scope:"DRM_SYSFS_DIAGNOSTIC_ONLY",
                ollama_device_mapping_verified:false
            });
            const payload=()=>({
                schema:"post-apollo.forest.performance-capacity.readonly-p2c",
                status:"OBSERVED",provider:"ollama",ollama_version:"0.32.14",
                selected_model:null,installed_models:[{name:"qwen3:1.7b",size_bytes:50000}],
                installed_model_count:1,resident_models:[],resident_model_count:0,
                host_visible_cpu_threads:16,process_affinity_cpu_threads:8,
                host_mem_available_mib:2280,gpu_devices:[card()],
                gpu_sysfs_status:"COUNTERS_OBSERVED",gpu_sysfs_device_count:1,
                gpu_metrics_are_free_allocatable_vram:false,
                ollama_device_mapping_verified:false,resource_budget_established:false,
                model_requirements_established:false,exclusive_capacity_reserved:false,
                generation_requested:false,model_load_requested:false,
                benchmark_permitted:false,c5_authority:"NOT_EVALUATED",
                permission_granted:false,production_authority:false
            });
            const raw=JSON.stringify(payload());
            const okay=p.parseSnapshot(raw);
            assert.strictEqual(okay.valid,true);
            assert.strictEqual(okay.status,"OBSERVED");
            assert.strictEqual(okay.authority,false);
            assert.strictEqual(okay.data.hostRam,"2280");
            assert.strictEqual(okay.data.cpuVisible,"16");
            assert.strictEqual(okay.data.cpuAffinity,"8");
            assert.strictEqual(okay.data.gpuCount,1);
            assert.strictEqual(okay.data.gpuCards[0].card,"card0");
            assert.strictEqual(okay.data.gpuCards[0].totalMiB,"4096");
            assert.strictEqual(okay.data.gpuCards[0].usedMiB,"3072");
            assert.strictEqual(okay.data.gpuCards[0].headroomMiB,"1024");
            const unknown=payload();
            unknown.host_mem_available_mib=null;
            unknown.process_affinity_cpu_threads=null;
            unknown.gpu_devices=[];
            unknown.gpu_sysfs_device_count=0;
            unknown.gpu_sysfs_status="UNAVAILABLE";
            const missing=p.parseSnapshot(JSON.stringify(unknown));
            assert.strictEqual(missing.valid,true);
            assert.strictEqual(missing.data.gpuCount,0);
            assert.strictEqual(missing.data.hostRam,"?");
            assert.strictEqual(missing.data.cpuAffinity,"?");
            const partial=payload();
            partial.gpu_devices[0].vram_used_bytes_reported=null;
            partial.gpu_devices[0].vram_headroom_bytes_estimated=null;
            const nullable=p.parseSnapshot(JSON.stringify(partial));
            assert.strictEqual(nullable.valid,true);
            assert.strictEqual(nullable.data.gpuCards[0].usedMiB,"?");
            assert.strictEqual(nullable.data.gpuCards[0].headroomMiB,"?");
            const broken=[
                {production_authority:true}, {permission_granted:true},
                {benchmark_permitted:true}, {generation_requested:true},
                {model_load_requested:true}, {resource_budget_established:true},
                {exclusive_capacity_reserved:true},{ollama_device_mapping_verified:true},
                {gpu_metrics_are_free_allocatable_vram:true},
                {c5_authority:"PERMITTED"},{selected_model:{model:"x"}},
                {host_mem_available_mib:-2},{host_mem_available_mib:1.5},
                {host_mem_available_mib:Number.MAX_SAFE_INTEGER+1},
                {process_affinity_cpu_threads:0},{process_affinity_cpu_threads:65537},
                {gpu_sysfs_device_count:0},{gpu_sysfs_status:"UNAVAILABLE"},
                {installed_model_count:0},{resident_model_count:1},
                {provider:"other"},{schema:"invalid"},
            ];
            for(const patch of broken) {
                const r=p.parseSnapshot(JSON.stringify({...payload(),...patch}));
                assert.strictEqual(r.valid,false,JSON.stringify(patch));
                assert.strictEqual(r.data.gpuCards.length,0);
                assert.strictEqual(r.authority,false);
            }
            const badGpu=[
                {card:"card8"},{card:"../../sys"},{vram_total_bytes_reported:-1},
                {vram_used_bytes_reported:1.25},{vram_headroom_bytes_estimated:99},
                {measurement_scope:"REAL_FREE_VRAM"},
                {ollama_device_mapping_verified:true}
            ];
            for(const patch of badGpu) {
                const r=payload();
                r.gpu_devices=[{...card(),...patch}];
                assert.strictEqual(p.parseSnapshot(JSON.stringify(r)).valid,false,
                                   JSON.stringify(patch));
            }
            const dup=payload();
            dup.gpu_devices=[card(),card()];
            dup.gpu_sysfs_device_count=2;
            assert.strictEqual(p.parseSnapshot(JSON.stringify(dup)).valid,false);
            assert.strictEqual(p.parseSnapshot("x").valid,false);
            assert.strictEqual(p.parseSnapshot("[").valid,false);
            assert.strictEqual(p.parseSnapshot(" ".repeat(1048577)).valid,false);
            const err={
                schema:payload().schema,status:"UNAVAILABLE",
                reason:"LOCAL_OBSERVATION_UNAVAILABLE",
                generation_requested:false,model_load_requested:false,
                benchmark_permitted:false,permission_granted:false,
                production_authority:false
            };
            assert.strictEqual(p.parseSnapshot(JSON.stringify(err)).valid,true);
            assert.strictEqual(p.parseSnapshot(JSON.stringify(err)).status,"UNAVAILABLE");
            const streams=[
                s=>p.captureStdout(s,raw),
                s=>p.captureStderr(s,""),
                s=>p.captureExit(s,0,0)
            ];
            for(const order of [[0,1,2],[0,2,1],[1,0,2],[1,2,0],[2,0,1],[2,1,0]]) {
                let state=p.beginScan();
                for(let i=0;i<3;i++){
                    state=streams[order[i]](state);
                    if(i<2){
                        assert.strictEqual(state.complete,false);
                        assert.strictEqual(state.data.gpuCards.length,0);
                    }
                }
                assert.strictEqual(state.complete,true);
                assert.strictEqual(state.status,"OBSERVED");
                assert.strictEqual(state.data.gpuCount,1);
            }
            const failed=[
                [raw,"error",0,0],[raw,"",1,0],[raw,"",0,1],
                ["invalid","",0,0],[JSON.stringify(err),"",0,0]
            ];
            for(const [out,stderr,code,exit] of failed) {
                let state=p.beginScan();
                state=p.captureStdout(state,out);
                state=p.captureStderr(state,stderr);
                state=p.captureExit(state,code,exit);
                assert.strictEqual(state.status,"UNAVAILABLE");
                assert.strictEqual(state.data.gpuCards.length,0);
            }
            let stale=p.beginScan();
            stale=p.captureStdout(stale,raw);
            stale=p.captureStdout(stale,raw);
            stale=p.captureStderr(stale,"");
            stale=p.captureExit(stale,0,0);
            assert.strictEqual(stale.status,"UNAVAILABLE");
            assert.strictEqual(stale.data.gpuCards.length,0);
        """)
        policy = ROOT / "services/forest/ForestCapacityPolicy.js"
        r = subprocess.run(["node","-e",js,str(policy)],capture_output=True,
                           text=True,check=False)
        self.assertEqual(r.returncode,0,r.stderr)


if __name__=="__main__":
    unittest.main()
