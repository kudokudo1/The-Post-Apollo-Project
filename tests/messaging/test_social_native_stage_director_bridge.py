#!/usr/bin/env python3
"""Social W's compositor-native handoff and exact-identity fallback contract."""
import importlib.util
from pathlib import Path
import subprocess
import sys
import time
import unittest

ROOT=Path(__file__).resolve().parents[2]
SOURCE=ROOT/"widgets/messanger/DiscordGeometry.py"
spec=importlib.util.spec_from_file_location("social_geometry", SOURCE)
g=importlib.util.module_from_spec(spec)
spec.loader.exec_module(g)


def pair_snapshot(host_id=81, guest_id=92, guest_shell="xdg_shell"):
    return {
        "social": {
            "rect":{"x":120,"y":110,"width":1000,"height":700},
            "focused":False,"visible":True,
            "conId":host_id,"shell":"xdg_shell"},
        "discord": {
            "rect":{"x":231,"y":111,"width":888,"height":698},
            "focused":True,"visible":True,"kind":"main",
            "conId":guest_id,"shell":guest_shell},
    }


class Commands:
    def __init__(self, supported=True):
        self.commands=[]
        self.supported=supported
    def request(self, typ, command=""):
        if typ == g.IPC_COMMAND:
            self.commands.append(command)
            if not self.supported:
                return [{"success":False,"error":"Unknown command"}]
            return [{"success":True}]
        raise AssertionError("unexpected Sway IPC read")
    def close(self):
        pass


class SingletonScratchpadDockTests(unittest.TestCase):
    """Observed live topology: exact native guest nested in two split wrappers."""
    def tree(self, *, sibling=False, wrapped=True, host_moved=False):
        host=dict(id=81,type="floating_con",name="QS_SOCIAL_MENU",shell="xdg_shell",
                  visible=True,fullscreen_mode=0,rect=dict(x=121 if host_moved else 120,y=110,width=1000,height=700))
        guest=dict(id=92,type="con" if wrapped else "floating_con",app_id="dev.vencord.Vesktop",
                   name="Synthetic guest",shell="xdg_shell",visible=True,fullscreen_mode=0,
                   rect=dict(x=232,y=109,width=1000,height=700))
        if wrapped:
            inner=dict(id=94,type="con",fullscreen_mode=0,nodes=[guest],floating_nodes=[])
            if sibling: inner["nodes"].append(dict(id=99,type="con",visible=True))
            guest=dict(id=93,type="floating_con",fullscreen_mode=0,scratchpad_state="fresh",
                       nodes=[inner],floating_nodes=[])
        work=dict(id=6,type="workspace",nodes=[],floating_nodes=[host,guest])
        return dict(type="root",nodes=[dict(type="output",nodes=[work])])

    class Peer:
        def __init__(self, owner, *, sibling=False, fail=False, changed=False, already=False):
            self.owner=owner; self.sibling=sibling; self.fail=fail; self.changed=changed
            self.already=already; self.wrapped=True; self.commands=[]
        def request(self, typ, command=""):
            if typ==g.IPC_GET_TREE:
                return self.owner.tree(sibling=self.sibling,wrapped=self.wrapped,host_moved=(self.changed and not self.wrapped))
            self.commands.append(command)
            if command=="stage_director_social status":
                return [{"success":self.already,"error":"Stage Director Social has no current native pair"}]
            if command=='[con_id="92"] split none':
                if not self.fail: self.wrapped=False
                return [{"success":not self.fail}]
            return [{"success":True}]

    def bridge(self, **kwargs):
        bridge=g.Bridge(.008,prefer_owned_legacy=True)
        bridge.command_ipc=peer=self.Peer(self,**kwargs)
        bridge.discord_selected=True; bridge.discord_ready=True; bridge.discord_docked=False
        bridge.discord_visible=True; bridge.discord_kind="main"; bridge.discord_con_id=92
        bridge.queue_sync(dict(op="sync",target="discord",x=999,y=777,width=500,height=500,setup=True,focus=False))
        return bridge,peer

    def test_flatten_singleton_wrapper_then_exact_host_slot(self):
        bridge,peer=self.bridge()
        self.assertEqual(g.exact_social_guest_wrap(self.tree(),92),
                         ("WRAPPED",81,6,(120,110,1000,700)))
        self.assertTrue(bridge.execute_next_geometry_command())
        self.assertEqual(peer.commands[:2],
                         ["stage_director_social status",'[con_id="92"] split none'])
        self.assertEqual(peer.commands[2],
            '[con_id="92"] floating enable; [con_id="92"] border none; '
            '[con_id="92"] resize set width 888 px height 698 px; '
            '[con_id="92"] move absolute position 231 px 111 px')
        self.assertFalse(peer.wrapped)

    def test_never_flatten_siblings_existing_pair_or_failed_readback(self):
        for kwargs in (dict(sibling=True),dict(already=True),dict(fail=True),dict(changed=True)):
            bridge,peer=self.bridge(**kwargs)
            self.assertTrue(bridge.execute_next_geometry_command())
            self.assertFalse(any("resize set" in c for c in peer.commands),kwargs)
            if kwargs.get("sibling") or kwargs.get("already"):
                self.assertFalse(any("split none" in c for c in peer.commands),kwargs)

class NativePairTests(unittest.TestCase):
    def setUp(self):
        self.bridge=g.Bridge(0.008)
        self.bridge.discord_selected=True
        self.bridge.discord_ready=True
        self.bridge.discord_docked=True
        self.bridge.discord_kind="main"
        self.bridge.native_pair_ipc=Commands()

    def test_admit_once_and_stop_python_follower(self):
        snapshot=pair_snapshot()
        self.assertTrue(self.bridge.update_native_pair(snapshot))
        self.assertEqual(self.bridge.native_pair_key,(81,92,110,1))
        self.assertEqual(self.bridge.native_pair_ipc.commands,
                         ["stage_director_social pair 81 92 110 1"])
        snapshot["nativeStageDirector"]=True
        self.bridge.fast_follow(snapshot)
        self.assertIsNone(snapshot["fastLeader"])
        self.assertIsNone(snapshot["shared"])
        self.assertEqual(self.bridge.pending_sync,{})
        self.assertTrue(self.bridge.update_native_pair(snapshot))
        self.assertEqual(len(self.bridge.native_pair_ipc.commands),1)
        self.bridge.native_pair_probe_at=0
        self.assertTrue(self.bridge.update_native_pair(snapshot))
        self.assertEqual(self.bridge.native_pair_ipc.commands[-1],
                         "stage_director_social status")

    def test_refuse_until_docked_and_exact_geometry(self):
        snapshot=pair_snapshot()
        self.bridge.discord_docked=False
        self.assertFalse(self.bridge.update_native_pair(snapshot))
        self.bridge.discord_docked=True
        snapshot["discord"]["rect"]["x"]+=1
        self.assertFalse(self.bridge.update_native_pair(snapshot))
        snapshot["discord"]["rect"]["x"]-=1
        self.assertTrue(self.bridge.update_native_pair(snapshot))

    def test_splash_xwayland_hidden_and_missing_identity(self):
        for change in ("splash","xwayland","hidden","missing"):
            with self.subTest(change=change):
                b=g.Bridge(0.008)
                b.discord_selected=b.discord_ready=b.discord_docked=True
                b.discord_kind="main"
                b.native_pair_ipc=Commands()
                snap=pair_snapshot()
                if change=="splash": b.discord_kind="splash"
                if change=="xwayland": snap["discord"]["shell"]="xwayland"
                if change=="hidden": snap["discord"]["visible"]=False
                if change=="missing": snap["social"]["conId"]=None
                self.assertFalse(b.update_native_pair(snap))
                self.assertEqual(b.native_pair_ipc.commands,[])

    def test_legacy_fallback_and_identity_replacement(self):
        self.bridge.native_pair_ipc=Commands(supported=False)
        snap=pair_snapshot()
        self.assertFalse(self.bridge.update_native_pair(snap))
        self.assertIsNone(self.bridge.native_pair_key)
        self.assertEqual(len(self.bridge.native_pair_ipc.commands),1)
        # Old SwayPX cannot be spammed at 8ms.
        self.assertFalse(self.bridge.update_native_pair(snap))
        self.assertEqual(len(self.bridge.native_pair_ipc.commands),1)
        self.bridge.native_pair_retry_at=0
        self.bridge.native_pair_ipc=Commands()
        self.assertTrue(self.bridge.update_native_pair(snap))
        changed=pair_snapshot(81,93)
        self.assertTrue(self.bridge.update_native_pair(changed))
        self.assertEqual(self.bridge.native_pair_ipc.commands[-2:],
                         ["stage_director_social clear",
                          "stage_director_social pair 81 93 110 1"])
        self.bridge.discord_docked=False
        self.assertFalse(self.bridge.update_native_pair(changed))
        self.assertEqual(self.bridge.native_pair_ipc.commands[-1],
                         "stage_director_social clear")

    def test_native_status_rejected_recovers_legacy(self):
        snap=pair_snapshot()
        self.assertTrue(self.bridge.update_native_pair(snap))
        self.bridge.native_pair_ipc.supported=False
        self.bridge.native_pair_probe_at=0
        self.assertFalse(self.bridge.update_native_pair(snap))
        self.assertIsNone(self.bridge.native_pair_key)
        snap["nativeStageDirector"]=False
        snap["discord"]["rect"]["x"] += 12
        self.bridge.fast_follow(snap)
        self.assertEqual(snap["fastLeader"],"discord")
        self.assertIn("social",self.bridge.pending_sync)

    def test_helper_exits_after_quickshell_pipe_closes(self):
        # The production Quickshell restart intentionally SIGKILLs the old
        # owner. Its stdin pipe closes even though the child has no signal.
        # Without the EOF -> stop_event fix, Bridge.poll_loop survives
        # indefinitely and each restart leaks another 8ms polling worker.
        for watching in (False, True):
            with self.subTest(watching=watching):
                child = subprocess.Popen(
                    [sys.executable, "-B", str(SOURCE), "--interval-ms", "8"],
                    stdin=subprocess.PIPE,
                    stdout=subprocess.DEVNULL,
                    stderr=subprocess.DEVNULL,
                    cwd=ROOT,
                )
                try:
                    self.assertIsNotNone(child.stdin)
                    if watching:
                        child.stdin.write(b'{"op":"watch","enabled":true}\n')
                        child.stdin.flush()
                    time.sleep(0.08)
                    self.assertIsNone(child.poll(), "helper exited before EOF")
                    child.stdin.close()
                    self.assertEqual(
                        child.wait(timeout=3), 0,
                        "helper did not stop after its owner's pipe closed")
                finally:
                    if child.stdin and not child.stdin.closed:
                        child.stdin.close()
                    if child.poll() is None:
                        child.kill()
                    child.wait(timeout=3)

    def test_social_qml_does_not_reintroduce_polling(self):
        qml=(ROOT/"widgets/messanger/MessagingW.qml").read_text()
        fn=qml.split("function reconcileGroupGeometry(payload)",1)[1]
        self.assertIn("if (payload.nativeStageDirector === true)",fn)
        native=fn.index("if (payload.nativeStageDirector === true)")
        legacy=fn.index("if (socialChanged && discordChanged)",native)
        self.assertLess(native,legacy)
        self.assertIn("adoptSocialGeometry(socialRect)",fn[native:legacy])


# DW7c: proposed asymmetric geometry, fixture only. Never passed to IPC.
# A new protocol must acknowledge this geometry before production may use it.
HEADER_HEIGHT = 56


def header_geometry_fixture(host, rail=110, inset=1):
    """Exact integral, output-local projection; deny rather than clamp."""
    if (set(host) != {"x", "y", "width", "height"}
            or any(type(v) is not int for v in host.values())
            or type(rail) is not int or not 40 <= rail <= 500
            or type(inset) is not int or not 0 <= inset <= 20
            or host["width"] < rail + 260
            or host["height"] < max(260, HEADER_HEIGHT + 2 * inset + 200)):
        return None
    return {
        "guest": {"x": host["x"] + rail + inset,
                  "y": host["y"] + HEADER_HEIGHT + inset,
                  "width": host["width"] - rail - 2 * inset,
                  "height": host["height"] - HEADER_HEIGHT - 2 * inset},
        "host_input": [
            {"x": 0, "y": 0, "width": host["width"], "height": HEADER_HEIGHT},
            {"x": 0, "y": HEADER_HEIGHT, "width": rail,
             "height": host["height"] - HEADER_HEIGHT},
        ],
    }


def inverse_header_geometry_fixture(guest, rail=110, inset=1):
    host = {"x": guest["x"] - rail - inset,
            "y": guest["y"] - HEADER_HEIGHT - inset,
            "width": guest["width"] + rail + 2 * inset,
            "height": guest["height"] + HEADER_HEIGHT + 2 * inset}
    projection = header_geometry_fixture(host, rail, inset)
    return host if projection and projection["guest"] == guest else None


def overlaps(a, b):
    return (a["x"] < b["x"] + b["width"]
            and b["x"] < a["x"] + a["width"]
            and a["y"] < b["y"] + b["height"]
            and b["y"] < a["y"] + a["height"])


class ProposedHeaderGeometryTests(unittest.TestCase):
    def test_round_trip_and_input_exclusion_across_outputs(self):
        for rail in (40, 110, 500):
            for inset in (0, 1, 20):
                for x, y in ((0, 0), (-1920, 100), (1920, -500)):
                    for w, h in ((rail + 260, max(260, 256 + 2 * inset)),
                                 (rail + 700, 900)):
                        with self.subTest(rail=rail, inset=inset, x=x, y=y, w=w, h=h):
                            host = dict(x=x, y=y, width=w, height=h)
                            proposed = header_geometry_fixture(host, rail, inset)
                            self.assertIsNotNone(proposed)
                            guest = proposed["guest"]
                            self.assertEqual(inverse_header_geometry_fixture(
                                guest, rail, inset), host)
                            local_guest = dict(guest, x=guest["x"] - x,
                                               y=guest["y"] - y)
                            for region in proposed["host_input"]:
                                self.assertFalse(overlaps(region, local_guest))
                                self.assertGreaterEqual(region["x"], 0)
                                self.assertGreaterEqual(region["y"], 0)
                                self.assertLessEqual(region["x"] + region["width"], w)
                                self.assertLessEqual(region["y"] + region["height"], h)
                            self.assertLessEqual(local_guest["x"] + guest["width"], w)
                            self.assertLessEqual(local_guest["y"] + guest["height"], h)

    def test_refuse_insufficient_or_nonintegral_geometry(self):
        host = dict(x=0, y=0, width=370, height=260)
        self.assertIsNotNone(header_geometry_fixture(host))
        for bad in (dict(host, width=369), dict(host, height=259),
                    dict(host, width=370.5), dict(host, x=True)):
            self.assertIsNone(header_geometry_fixture(bad))
        self.assertIsNone(header_geometry_fixture(host, rail=39))
        self.assertIsNone(header_geometry_fixture(host, inset=21))
        self.assertIsNone(header_geometry_fixture(host, inset=20))

    def test_real_v1_bridge_cannot_admit_header_offset(self):
        bridge = g.Bridge(0.008)
        bridge.discord_selected = bridge.discord_ready = bridge.discord_docked = True
        bridge.discord_kind = "main"
        bridge.native_pair_ipc = Commands()
        snap = pair_snapshot()
        host = snap["social"]["rect"]
        v1 = bridge.discord_from_shared(host)
        proposed = header_geometry_fixture(host)["guest"]
        self.assertEqual(proposed["y"] - v1["y"], HEADER_HEIGHT)
        self.assertEqual(v1["height"] - proposed["height"], HEADER_HEIGHT)
        self.assertNotEqual(bridge.shared_from_discord(proposed), host)
        snap["discord"]["rect"] = proposed
        self.assertFalse(bridge.update_native_pair(snap))
        self.assertEqual(bridge.native_pair_ipc.commands, [])
        self.assertIsNone(bridge.native_pair_key)
        # The verified legacy layout still admits the existing pair.
        snap["discord"]["rect"] = v1
        self.assertTrue(bridge.update_native_pair(snap))
        self.assertEqual(bridge.native_pair_ipc.commands,
                         ["stage_director_social pair 81 92 110 1"])

    def test_v2_projection_matches_independent_fixture(self):
        for rail in (40,110,500):
            for inset in (0,1,20):
                for x,y in ((0,0),(-1920,120),(240,-1080)):
                    for w,h in ((rail+260,max(260,256+2*inset)),(1400,900)):
                        host=dict(x=x,y=y,width=w,height=h)
                        expected=header_geometry_fixture(host,rail,inset)["guest"]
                        self.assertEqual(g.header_pair_rect(host,rail,inset),expected)
                        self.assertEqual(g.header_pair_rect(expected,rail,inset,inverse=True),host)
        for host in (None,{},dict(x=0,y=0,width=1000,height=250),
                     dict(x=0,y=0,width=369,height=700),
                     dict(x=0.5,y=0,width=1000,height=700),
                     dict(x=True,y=0,width=1000,height=700),
                     dict(x=2**31-100,y=0,width=1000,height=700)):
            self.assertIsNone(g.header_pair_rect(host,110,1))

    def candidate(self, supported=True):
        bridge=g.Bridge(0.008,header_candidate=True)
        bridge.discord_selected=bridge.discord_ready=bridge.discord_docked=True
        bridge.discord_kind="main"
        bridge.native_pair_ipc=Commands(supported)
        snap=pair_snapshot()
        snap["discord"]["rect"]=header_geometry_fixture(snap["social"]["rect"])["guest"]
        return bridge,snap

    def test_v2_exact_admission_and_probe(self):
        bridge,snap=self.candidate()
        self.assertTrue(bridge.update_native_pair(snap))
        self.assertEqual(bridge.native_pair_key,(81,92,110,1,56))
        self.assertEqual(bridge.native_pair_ipc.commands,[
            "stage_director_social supports header-v2",
            "stage_director_social pair_v2 81 92 110 1 56"])
        self.assertTrue(bridge.update_native_pair(snap))
        self.assertEqual(len(bridge.native_pair_ipc.commands),2)
        bridge.native_pair_probe_at=0
        self.assertTrue(bridge.update_native_pair(snap))
        self.assertEqual(bridge.native_pair_ipc.commands[-1],"stage_director_social status")

    def test_v2_old_compositor_and_wrong_slot_never_use_v1_fallback(self):
        bridge,snap=self.candidate(False)
        self.assertFalse(bridge.update_native_pair(snap))
        self.assertEqual(bridge.native_pair_ipc.commands,["stage_director_social supports header-v2"])
        self.assertFalse(bridge.update_native_pair(snap))
        self.assertEqual(len(bridge.native_pair_ipc.commands),1)
        bridge.fast_follow(snap)
        self.assertIsNone(snap["fastLeader"])
        self.assertEqual(bridge.pending_sync,{})
        bridge.native_pair_retry_at=0
        bridge.native_pair_ipc=Commands()
        snap["discord"]["rect"]=pair_snapshot()["discord"]["rect"]
        self.assertFalse(bridge.update_native_pair(snap))
        self.assertEqual(bridge.native_pair_ipc.commands,[])
        self.assertIsNone(bridge.native_pair_key)

    def test_v2_refused_pair_and_status_loss(self):
        bridge,snap=self.candidate()
        class RefusedPair(Commands):
            def request(self,typ,command=""):
                result=super().request(typ,command)
                return [{"success":False}] if "pair_v2" in command else result
        bridge.native_pair_ipc=RefusedPair()
        self.assertFalse(bridge.update_native_pair(snap))
        self.assertIsNone(bridge.native_pair_key)
        self.assertEqual(len(bridge.native_pair_ipc.commands),2)
        bridge.native_pair_retry_at=0
        bridge.native_pair_ipc=Commands()
        self.assertTrue(bridge.update_native_pair(snap))
        bridge.native_pair_ipc.supported=False
        bridge.native_pair_probe_at=0
        self.assertFalse(bridge.update_native_pair(snap))
        self.assertIsNone(bridge.native_pair_key)
        bridge.fast_follow(snap)
        self.assertEqual(bridge.pending_sync,{})

    def test_v2_identity_replacement_and_candidate_launch_refusal(self):
        bridge,snap=self.candidate()
        self.assertTrue(bridge.update_native_pair(snap))
        snap["discord"]["conId"]=93
        self.assertTrue(bridge.update_native_pair(snap))
        self.assertEqual(bridge.native_pair_ipc.commands[-3:],[
            "stage_director_social clear",
            "stage_director_social supports header-v2",
            "stage_director_social pair_v2 81 93 110 1 56"])
        snap["discord"]["visible"]=False
        self.assertFalse(bridge.update_native_pair(snap))
        self.assertEqual(bridge.native_pair_ipc.commands[-1],"stage_director_social clear")
        with self.assertRaisesRegex(RuntimeError,"coordinated owner activation"):
            bridge.run()
        self.assertFalse(g.Bridge(0.008).header_candidate)

    def test_production_header_stays_out_of_external_actor(self):
        qml = (ROOT / "widgets/messanger/MessagingW.qml").read_text()
        gate = qml.split("readonly property bool nativeChromeActive:", 1)[1].split(
            "readonly property int nativeHeaderHeight:", 1)[0]
        self.assertIn("!messagingWindow.externalSelected", gate)
        self.assertIn("!appSelector.phoneOpen", gate)
        self.assertIn("discordY: sharedPanelY + discordInset", qml)
        self.assertIn("discordHeight: Math.max(1, sharedPanelHeight - (discordInset * 2))", qml)
        self.assertIn("y: phonePane.stageHoleY", qml)
        self.assertIn("? messagingWindow.appSelectorWidth : socialWindow.width", qml)


class OwnedReceiptTests(unittest.TestCase):
    class Peer:
        def __init__(self):
            self.commands=[]
            self.connected=False
            self.supported=True
            self.token=None
            self.fail=None
            host=pair_snapshot()["social"]["rect"]
            self.tree={"type":"root","nodes":[
                {"id":81,"name":"QS_SOCIAL_MENU","visible":True,
                 "shell":"xdg_shell","rect":host},
                {"id":92,"name":"Discord","app_id":"vesktop","visible":True,
                 "shell":"xdg_shell","rect":g.header_pair_rect(host,110,1)}]}
        def connect(self):
            self.connected=True
        def close(self):
            self.connected=False
        def request(self,typ,command=""):
            if not self.connected:
                raise ConnectionError("closed")
            if typ==g.IPC_GET_TREE:
                return self.tree
            self.commands.append(command)
            parts=command.split()
            op=parts[1]
            if self.fail==op:
                raise ConnectionError("lost")
            if op=="supports":
                ok=self.supported
            elif op=="pair_owned_v2":
                ok=self.token is None or self.token==parts[-1]
                if ok: self.token=parts[-1]
            elif op in ("status_owned_v2","clear_owned_v2"):
                ok=self.token==parts[-1]
                if ok and op=="clear_owned_v2": self.token=None
            else:
                raise AssertionError("unowned operation")
            return [{"success":ok}]

    def make(self):
        peer=self.Peer()
        bridge=g.Bridge(.008,header_candidate=True)
        bridge.discord_selected=bridge.discord_ready=bridge.discord_docked=True
        bridge.discord_kind="main"
        return peer,bridge.new_owned_header_transaction(1,2,81,92,ipc=peer)

    def test_receipt_matches_policy_and_tracks_geometry(self):
        peer,t=self.make()
        ack=t.begin()
        self.assertIsNotNone(ack)
        self.assertEqual(set(ack),{"protocol","active","epoch","requestId","hostId",
                         "guestId","rail","inset","reserve","host","guest"})
        self.assertEqual((ack["epoch"],ack["requestId"],ack["hostId"],ack["guestId"],
                          ack["reserve"]),(1,2,81,92,56))
        self.assertEqual(len(peer.token),32)
        self.assertNotIn(peer.token,str(ack))
        for node in peer.tree["nodes"]: node["rect"]["x"]-=1920
        updated=t.receipt()
        self.assertEqual(updated["host"]["x"],ack["host"]["x"]-1920)
        self.assertTrue(t.clear())
        self.assertIsNone(t.receipt())
        self.assertIsNone(t.begin())

    def test_both_native_motion_leaders_keep_exact_receipt_after_one_commit_lags(self):
        from copy import deepcopy
        for leader in (0, 1):
            peer, tx = self.make()
            original = tx.begin()
            self.assertIsNotNone(original)
            # Only leader's committed rectangle is initially observable.
            peer.tree["nodes"][leader]["rect"]["x"] += 43
            peer.tree["nodes"][leader]["rect"]["y"] -= 17
            first = deepcopy(peer.tree)
            follower = 1 - leader
            peer.tree["nodes"][follower]["rect"]["x"] += 43
            peer.tree["nodes"][follower]["rect"]["y"] -= 17
            calls, request = [], peer.request
            def receive(typ, command=""):
                if typ == g.IPC_GET_TREE:
                    calls.append(typ)
                    if len(calls) == 1: return first
                return request(typ, command)
            peer.request = receive
            before = len(peer.commands)
            receipt = tx.receipt()
            self.assertIsNotNone(receipt, leader)
            self.assertEqual(len(calls), 2)
            self.assertEqual(receipt["host"]["x"], original["host"]["x"] + 43)
            self.assertEqual(receipt["guest"]["y"], original["guest"]["y"] - 17)
            self.assertTrue(all("status_owned_v2" in c for c in peer.commands[before:]))
            self.assertEqual(tx.state, "ACTIVE")

    def test_pending_motion_does_not_resample_replaced_owner(self):
        peer, tx = self.make()
        self.assertIsNotNone(tx.begin())
        calls, request = [], peer.request
        def receive(typ, command=""):
            if typ == g.IPC_GET_TREE:
                calls.append(typ)
                peer.tree["nodes"][1]["rect"]["x"] += 1
                peer.token = "f" * 32
            return request(typ, command)
        peer.request = receive
        self.assertIsNone(tx.receipt())
        self.assertEqual(len(calls), 1)
        self.assertEqual(tx.state, "HOLD")

    def test_unsupported_wrong_slot_ambiguous_and_replaced(self):
        for change in ("unsupported","slot","ambiguous","replacement","shell"):
            peer,t=self.make()
            if change=="unsupported": peer.supported=False
            if change=="slot": peer.tree["nodes"][1]["rect"]["y"]-=56
            if change=="ambiguous": peer.tree["nodes"].append(dict(peer.tree["nodes"][0],id=82))
            if change=="replacement": peer.tree["nodes"][1]["id"]=93
            if change=="shell": peer.tree["nodes"][1]["shell"]="xwayland"
            self.assertIsNone(t.begin(),change)
            self.assertEqual(len(peer.commands),1)
            self.assertIsNone(t.begin())

    def test_status_loss_wrong_geometry_and_transport(self):
        for change in ("replacement","geometry","disconnect","token"):
            peer,t=self.make()
            self.assertIsNotNone(t.begin())
            if change=="replacement": peer.tree["nodes"][1]["id"]=93
            if change=="geometry": peer.tree["nodes"][1]["rect"]["height"]-=1
            if change=="disconnect": peer.fail="status_owned_v2"
            if change=="token": peer.token="f"*32
            self.assertIsNone(t.receipt(),change)
            self.assertIsNone(t.receipt())
            if change in ("disconnect","token"):
                self.assertFalse(t.clear())
                if change=="disconnect": self.assertEqual(t.state,"UNCERTAIN")
            else:
                self.assertTrue(t.clear())

    def test_lost_admission_never_replayed_and_legacy_gate(self):
        peer,t=self.make()
        peer.fail="pair_owned_v2"
        self.assertIsNone(t.begin())
        self.assertEqual(t.state,"UNCERTAIN")
        count=len(peer.commands)
        self.assertIsNone(t.begin())
        self.assertFalse(t.clear())
        self.assertEqual(len(peer.commands),count)
        with self.assertRaises(RuntimeError):
            g.Bridge(.008).new_owned_header_transaction(1,2,81,92,ipc=peer)


class OwnerTransportTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        sys.path.insert(0,str(SOURCE.parent))
        import SocialExternalHeaderTransport as transport
        cls.transport=transport

    class Peer(OwnedReceiptTests.Peer):
        def __init__(self):
            super().__init__()
            self.tree["nodes"][1]["rect"]=pair_snapshot()["discord"]["rect"]
            self.legacy=False
            self.moves=0
            self.bad_status=False
            self.drop_move=False

        def request(self,typ,command=""):
            if not self.connected:
                raise ConnectionError("closed")
            if typ==g.IPC_COMMAND and command=="stage_director_social status":
                self.commands.append(command)
                if self.legacy or self.token:
                    return [{"success":True}]
                return [{"success":False,"error":"unknown" if self.bad_status else
                         "Stage Director Social has no current native pair"}]
            if typ==g.IPC_COMMAND and command.startswith('[con_id='):
                self.commands.append(command)
                self.moves+=1
                import re
                m=re.fullmatch(r'\[con_id="92"\] resize set width (\d+) px height (\d+) px; \[con_id="92"\] move absolute position (-?\d+) px (-?\d+) px',command)
                if not m:
                    raise AssertionError("not exact guest resize/move")
                w,h,x,y=map(int,m.groups())
                self.tree["nodes"][1]["rect"]=dict(x=x,y=y,width=w,height=h)
                if self.drop_move:
                    raise ConnectionError("lost after mutation")
                return [{"success":True},{"success":True}]
            return super().request(typ,command)

    def make(self):
        p=self.Peer()
        t=self.transport.OwnerTransport(ipc=p,settle_seconds=.01)
        e=dict(epoch=1,requestId=2,hostId=81,guestId=92,rail=110,inset=1,sequence=0)
        return p,t,e

    def step(self,p,t,e,op,*,sequence=None):
        e["host"]=dict(p.tree["nodes"][0]["rect"])
        e["guest"]=dict(p.tree["nodes"][1]["rect"])
        e["sequence"]=e["sequence"]+1 if sequence is None else sequence
        return t.dispatch(op,dict(e))

    def test_actual_command_sequence_and_receipt(self):
        p,t,e=self.make()
        for op in ("probe","releaseLegacy","redockV2","admit"):
            self.assertTrue(self.step(p,t,e,op)["ok"],op)
        self.assertEqual(p.moves,1)
        self.assertEqual(t.phase,"ACTIVE")
        self.assertEqual(p.tree["nodes"][1]["rect"]["y"],167)
        r=self.step(p,t,e,"heartbeat")
        self.assertTrue(r["ok"])
        self.assertEqual(r["ack"]["guest"],r["sample"]["guest"])
        self.assertEqual(r["ack"]["reserve"],56)
        self.assertNotIn(p.token,str(r))
        self.assertFalse(self.step(p,t,e,"heartbeat",sequence=e["sequence"])["ok"])
        for op in ("revoke","restoreLegacy"):
            self.assertTrue(self.step(p,t,e,op)["ok"],op)
        self.assertEqual(p.moves,2)
        self.assertEqual(p.tree["nodes"][1]["rect"],pair_snapshot()["discord"]["rect"])
        self.assertEqual(t.phase,"CLOSED")
        self.assertFalse(p.connected)
        self.assertNotIn("stage_director_social clear",p.commands)

    def test_existing_pair_unknown_status_and_unsupported(self):
        for reason in ("legacy","unknown","unsupported"):
            p,t,e=self.make()
            p.legacy=reason=="legacy"
            p.bad_status=reason=="unknown"
            p.supported=reason!="unsupported"
            result=self.step(p,t,e,"probe")
            if reason=="unsupported":
                self.assertFalse(result["ok"])
                self.assertTrue(result["unchanged"])
            else:
                self.assertTrue(result["ok"])
                self.assertFalse(self.step(p,t,e,"releaseLegacy")["ok"])
                self.assertEqual(t.phase,"HOLD")
            self.assertEqual(p.moves,0)
            self.assertNotIn("stage_director_social clear",p.commands)

    def test_cancel_after_redock_and_lost_mutation(self):
        for drop in (False,True):
            p,t,e=self.make()
            self.assertTrue(self.step(p,t,e,"probe")["ok"])
            self.assertTrue(self.step(p,t,e,"releaseLegacy")["ok"])
            p.drop_move=drop
            result=self.step(p,t,e,"redockV2")
            self.assertEqual(result["ok"],not drop)
            if drop:
                self.assertEqual(t.phase,"HOLD")
                self.assertFalse(self.step(p,t,e,"redockV2")["ok"])
                self.assertFalse(self.step(p,t,e,"restoreLegacy")["ok"])
                self.assertEqual(p.moves,1)
            else:
                self.assertTrue(self.step(p,t,e,"restoreLegacy")["ok"])
                self.assertEqual(p.moves,2)
            self.assertFalse(any("pair_owned_v2" in x for x in p.commands))

    def test_changed_identity_and_stale_envelope_do_not_move(self):
        for mutation in ("identity","rect","request"):
            p,t,e=self.make()
            self.assertTrue(self.step(p,t,e,"probe")["ok"])
            self.assertTrue(self.step(p,t,e,"releaseLegacy")["ok"])
            e.update(host=dict(p.tree["nodes"][0]["rect"]),
                     guest=dict(p.tree["nodes"][1]["rect"]),sequence=3)
            if mutation=="identity": p.tree["nodes"][1]["id"]=93
            if mutation=="rect": e["guest"]["y"]+=1
            if mutation=="request": e["requestId"]+=1
            self.assertFalse(t.dispatch("redockV2",e)["ok"])
            self.assertEqual(p.moves,0)


class OwnedLegacyTransferTests(OwnerTransportTests):
    # Reuse the command/tree fixture, extending only the owned V1 commands.
    class LegacyPeer(OwnerTransportTests.Peer):
        def __init__(self):
            super().__init__()
            self.version=None

        def request(self,typ,command=""):
            if typ==g.IPC_COMMAND and "_owned_v" in command:
                if not self.connected:
                    raise ConnectionError("closed")
                self.commands.append(command)
                _,op,hid,gid,rail,inset,reserve,token=command.split()
                version=int(op[-1])
                if self.fail==op:
                    raise ConnectionError("lost")
                if op.startswith("pair_"):
                    ok=(self.token is None or (self.token==token and self.version==version))
                    ok=ok and (hid,gid,rail,inset,reserve)==("81","92","110","1","0" if version==1 else "56")
                    if ok:
                        self.token=token
                        self.version=version
                else:
                    ok=self.token==token and self.version==version
                    if ok and op.startswith("clear_"):
                        self.token=None
                        self.version=None
                return [{"success":ok}]
            return super().request(typ,command)

    def owned(self):
        p=self.LegacyPeer()
        b=g.Bridge(.008,owned_legacy_candidate=True)
        b.discord_selected=b.discord_ready=b.discord_docked=True
        b.discord_kind="main"
        ack=b.establish_owned_legacy(1,1,81,92,ipc=p)
        self.assertIsNotNone(ack)
        self.assertEqual(ack["protocol"],"legacy-v1")
        first=p.token
        legacy=b.take_owned_legacy()
        self.assertIsNotNone(legacy)
        self.assertIsNone(b.take_owned_legacy())
        t=self.transport.OwnerTransport(legacy_owner=legacy,settle_seconds=.01)
        e=dict(epoch=1,requestId=2,hostId=81,guestId=92,rail=110,inset=1,sequence=0)
        return p,b,t,e,first

    def test_owned_round_trip_and_fresh_restore(self):
        p,b,t,e,first=self.owned()
        for op in ("probe","releaseLegacy","redockV2","admit","heartbeat","revoke","restoreLegacy"):
            self.assertTrue(self.step(p,t,e,op)["ok"],op)
        self.assertEqual(p.version,1)
        self.assertNotEqual(p.token,first)
        self.assertEqual(p.moves,2)
        ack=b.accept_restored_legacy(t)
        self.assertIsNotNone(ack)
        self.assertIsNone(t.take_restored_legacy())
        self.assertEqual(b.legacy_owner_phase,"OWNED")
        self.assertFalse(any(x=="stage_director_social clear" for x in p.commands))
        self.assertTrue(p.connected)
        self.assertTrue(b.legacy_owner.clear())

    def test_cancel_before_and_after_release(self):
        for released in (False,True):
            p,b,t,e,first=self.owned()
            self.assertTrue(self.step(p,t,e,"probe")["ok"])
            if released:
                self.assertTrue(self.step(p,t,e,"releaseLegacy")["ok"])
            self.assertTrue(self.step(p,t,e,"cancelLegacy")["ok"])
            self.assertIsNotNone(b.accept_restored_legacy(t))
            self.assertEqual(p.token==first,not released)
            self.assertEqual(p.moves,0)

    def test_stale_owned_legacy_never_releases_replacement(self):
        p,b,t,e,first=self.owned()
        self.assertTrue(self.step(p,t,e,"probe")["ok"])
        p.token="f"*32
        self.assertFalse(self.step(p,t,e,"releaseLegacy")["ok"])
        self.assertEqual(t.phase,"HOLD")
        self.assertEqual(p.token,"f"*32)
        self.assertEqual(p.moves,0)
        self.assertIsNone(b.accept_restored_legacy(t))

    def test_candidate_launch_and_follower_remain_disabled(self):
        p,b,t,e,first=self.owned()
        self.assertFalse(b.update_native_pair(pair_snapshot()))
        b.fast_follow(pair_snapshot())
        self.assertEqual(b.pending_sync,{})
        with self.assertRaisesRegex(RuntimeError,"coordinated owner activation"):
            b.run()
        self.assertIsNone(g.Bridge(.008).establish_owned_legacy(1,1,81,92,ipc=p))


class CommandOwnershipBarrierTests(unittest.TestCase):
    class BlockingPeer:
        def __init__(self):
            self.entered=g.threading.Event()
            self.release=g.threading.Event()
            self.commands=[]
        def request(self,typ,command=""):
            self.commands.append(command)
            self.entered.set()
            if not self.release.wait(3):
                raise RuntimeError("fixture release timeout")
            return [{"success":True}]

    def test_inflight_command_drains_before_handoff(self):
        b=g.Bridge(.008,owned_legacy_candidate=True)
        p=self.BlockingPeer()
        b.command_ipc=p
        b.queue_command("first")
        b.queue_command("stale immediate")
        b.queue_sync(dict(target="social",x=0,y=0,width=1000,height=700))
        worker=g.threading.Thread(target=b.execute_next_geometry_command,daemon=True)
        finished=g.threading.Event()
        result=[]
        def freeze():
            result.append(b.freeze_geometry_commands(timeout=2))
            finished.set()
        owner=g.threading.Thread(target=freeze,daemon=True)
        try:
            worker.start()
            self.assertTrue(p.entered.wait(1))
            owner.start()
            self.assertTrue(b.command_frozen.wait(1))
            self.assertFalse(finished.is_set())
            b.queue_command("late immediate")
            b.queue_sync(dict(target="social",x=2,y=2,width=1000,height=700))
            p.release.set()
            worker.join(1)
            owner.join(1)
            self.assertEqual(result,[True])
            self.assertEqual(p.commands,["first"])
            self.assertEqual(b.pending_sync,{})
            self.assertEqual(list(b.immediate_commands),[])
            self.assertFalse(b.execute_next_geometry_command())
            self.assertFalse(b.resume_geometry_commands())
        finally:
            p.release.set()
            worker.join(3)
            if owner.ident is not None:
                owner.join(3)

    def test_barrier_timeout_stays_frozen(self):
        b=g.Bridge(.008,owned_legacy_candidate=True)
        p=self.BlockingPeer()
        b.command_ipc=p
        b.queue_command("first")
        worker=g.threading.Thread(target=b.execute_next_geometry_command,daemon=True)
        try:
            worker.start()
            self.assertTrue(p.entered.wait(1))
            self.assertFalse(b.freeze_geometry_commands(timeout=.01))
            self.assertTrue(b.command_frozen.is_set())
            b.queue_command("forbidden")
            p.release.set()
            worker.join(1)
            self.assertFalse(b.execute_next_geometry_command())
            self.assertEqual(p.commands,["first"])
        finally:
            p.release.set()
            worker.join(3)

    def test_verified_restore_required_to_resume_and_no_replay(self):
        p=OwnedLegacyTransferTests.LegacyPeer()
        b=g.Bridge(.008,owned_legacy_candidate=True)
        b.discord_selected=b.discord_ready=b.discord_docked=True
        b.discord_kind="main"
        self.assertIsNotNone(b.establish_owned_legacy(1,1,81,92,ipc=p))
        b.queue_command("stale")
        legacy=b.take_owned_legacy()
        self.assertIsNotNone(legacy)
        self.assertTrue(b.command_frozen.is_set())
        self.assertFalse(b.resume_geometry_commands())
        sys.path.insert(0,str(SOURCE.parent))
        from SocialExternalHeaderTransport import OwnerTransport
        t=OwnerTransport(legacy_owner=legacy,settle_seconds=.01)
        e=dict(epoch=1,requestId=2,hostId=81,guestId=92,rail=110,inset=1,
               sequence=0,host=pair_snapshot()["social"]["rect"],
               guest=pair_snapshot()["discord"]["rect"])
        for op in ("probe","cancelLegacy"):
            e["sequence"]+=1
            self.assertTrue(t.dispatch(op,e)["ok"])
        self.assertIsNotNone(b.accept_restored_legacy(t))
        self.assertTrue(b.command_frozen.is_set())
        self.assertTrue(b.resume_geometry_commands())
        self.assertFalse(b.command_frozen.is_set())
        self.assertFalse(b.execute_next_geometry_command())
        b.queue_command("fresh")
        q=self.BlockingPeer()
        q.release.set()
        b.command_ipc=q
        self.assertTrue(b.execute_next_geometry_command())
        self.assertEqual(q.commands,["fresh"])

    def test_stale_restore_cannot_reopen_gate(self):
        p=OwnedLegacyTransferTests.LegacyPeer()
        b=g.Bridge(.008,owned_legacy_candidate=True)
        b.discord_selected=b.discord_ready=b.discord_docked=True
        b.discord_kind="main"
        self.assertIsNotNone(b.establish_owned_legacy(1,1,81,92,ipc=p))
        self.assertTrue(b.freeze_geometry_commands())
        p.token="f"*32
        self.assertFalse(b.resume_geometry_commands())
        self.assertTrue(b.command_frozen.is_set())
        self.assertEqual(b.legacy_owner_phase,"HOLD")

    def test_legacy_default_cannot_freeze(self):
        b=g.Bridge(.008)
        self.assertFalse(b.freeze_geometry_commands())
        self.assertFalse(b.command_frozen.is_set())
        p=self.BlockingPeer()
        p.release.set()
        b.command_ipc=p
        b.queue_command("legacy")
        self.assertTrue(b.execute_next_geometry_command())
        self.assertEqual(p.commands,["legacy"])


class OwnerSessionTests(unittest.TestCase):
    def make(self):
        sys.path.insert(0,str(SOURCE.parent))
        from SocialExternalHeaderTransport import OwnerTransport
        p=OwnedLegacyTransferTests.LegacyPeer()
        b=g.Bridge(.008,owned_legacy_candidate=True)
        s=g.OwnerSession(b,ipc=p,transport_factory=OwnerTransport)
        e=dict(epoch=1,requestId=2,hostId=81,guestId=92,rail=110,inset=1,sequence=0)
        return p,b,s,e

    def step(self,p,s,e,op,sequence=None):
        e["host"]=dict(p.tree["nodes"][0]["rect"])
        e["guest"]=dict(p.tree["nodes"][1]["rect"])
        e["sequence"]=e["sequence"]+1 if sequence is None else sequence
        import json
        packet=json.loads(json.dumps(dict(op="headerOwner",operation=op,envelope=e)))
        return json.loads(json.dumps(s.dispatch(packet)))

    def test_session_full_roundtrip_and_explicit_finish(self):
        p,b,s,e=self.make()
        self.assertIsNone(s.dispatch({"op":"sync"}))
        for op in ("establish","probe","releaseLegacy","redockV2","admit","heartbeat","revoke","restoreLegacy"):
            r=self.step(p,s,e,op)
            self.assertTrue(r["ok"],op)
            self.assertEqual(r["event"],"headerOwnerReply")
            self.assertNotIn(p.token or "not-a-token",str(r))
        self.assertTrue(r["legacyReturned"])
        self.assertEqual(s.phase,"RESTORED")
        self.assertFalse(b.command_frozen.is_set())
        self.assertEqual(p.version,1)
        self.assertTrue(self.step(p,s,e,"finish")["ok"])
        self.assertEqual(s.phase,"FINISHED")
        self.assertIsNone(p.token)
        self.assertNotIn("stage_director_social clear",p.commands)

    def test_cancel_and_duplicate_messages(self):
        p,b,s,e=self.make()
        for op in ("establish","probe","releaseLegacy"):
            self.assertTrue(self.step(p,s,e,op)["ok"])
        count=len(p.commands)
        self.assertFalse(self.step(p,s,e,"redockV2",sequence=e["sequence"])["ok"])
        self.assertEqual(len(p.commands),count)
        r=self.step(p,s,e,"cancelLegacy")
        self.assertTrue(r["ok"] and r["legacyReturned"])
        self.assertEqual(p.moves,0)
        self.assertTrue(self.step(p,s,e,"finish")["ok"])

    def test_uncertain_mutation_stops_session_and_no_eof_clear(self):
        p,b,s,e=self.make()
        for op in ("establish","probe","releaseLegacy"):
            self.assertTrue(self.step(p,s,e,op)["ok"])
        p.drop_move=True
        self.assertFalse(self.step(p,s,e,"redockV2")["ok"])
        self.assertEqual(s.phase,"HOLD")
        self.assertTrue(b.command_frozen.is_set())
        count=len(p.commands)
        self.assertFalse(self.step(p,s,e,"finish")["ok"])
        s.close()
        self.assertEqual(len(p.commands),count)
        self.assertEqual(p.moves,1)

    def test_default_helper_refuses_owner_session(self):
        with self.assertRaises(ValueError):
            g.OwnerSession(g.Bridge(.008))


class LiveOwnedLegacyTests(unittest.TestCase):
    def make(self):
        p=OwnedLegacyTransferTests.LegacyPeer()
        b=g.Bridge(.008,prefer_owned_legacy=True)
        b.discord_selected=b.discord_ready=b.discord_docked=True
        b.discord_kind="main"
        b.native_pair_ipc=Commands()
        b.new_live_owner_ipc=lambda:p
        return b,p

    def test_live_owned_admission_status_and_release(self):
        b,p=self.make()
        s=pair_snapshot()
        self.assertTrue(b.update_native_pair(s))
        self.assertEqual(s["ownedLegacyState"],"OWNED")
        self.assertEqual(p.version,1)
        self.assertEqual(b.native_pair_ipc.commands,[])
        b.live_owner_probe_at=0
        self.assertTrue(b.update_native_pair(s))
        b.discord_docked=False
        self.assertFalse(b.update_native_pair(s))
        self.assertIsNone(p.token)
        self.assertIsNone(b.live_owner)
        self.assertEqual(b.native_pair_ipc.commands,[])

    def test_old_compositor_compatibility(self):
        b,p=self.make()
        p.supported=False
        s=pair_snapshot()
        self.assertTrue(b.update_native_pair(s))
        self.assertEqual(s["ownedLegacyState"],"LEGACY")
        self.assertEqual(s["ownedLegacyReason"],"COMPOSITOR_UNSUPPORTED")
        self.assertTrue(b.update_native_pair(s))
        self.assertEqual(s["ownedLegacyReason"],"COMPOSITOR_UNSUPPORTED")
        self.assertEqual(b.native_pair_ipc.commands,["stage_director_social pair 81 92 110 1"])
        self.assertFalse(p.connected)

    def test_status_loss_never_runs_global_follower(self):
        b,p=self.make()
        s=pair_snapshot()
        self.assertTrue(b.update_native_pair(s))
        p.token="f"*32
        b.live_owner_probe_at=0
        self.assertFalse(b.update_native_pair(s))
        self.assertEqual(s["ownedLegacyState"],"HOLD")
        s["nativeStageDirector"]=False
        b.fast_follow(s)
        b.queue_command("forbidden")
        self.assertEqual(list(b.immediate_commands),[])
        self.assertEqual(b.pending_sync,{})
        self.assertEqual(b.native_pair_ipc.commands,[])

    def test_no_claim_of_existing_pair(self):
        b,p=self.make()
        p.token="f"*32
        p.version=1
        self.assertFalse(b.update_native_pair(pair_snapshot()))
        self.assertTrue(b.live_owner_hold)
        self.assertEqual(p.token,"f"*32)
        self.assertEqual(b.native_pair_ipc.commands,[])


class LiveHeaderLaneTests(LiveOwnedLegacyTests):
    def begin_lane(self):
        sys.path.insert(0,str(SOURCE.parent))
        b,p=self.make()
        self.assertTrue(b.update_native_pair(pair_snapshot()))
        e=dict(epoch=1,requestId=2,hostId=81,guestId=92,rail=110,inset=1,sequence=0)
        return b,p,e

    def step(self,b,p,e,op):
        e.update(host=dict(p.tree["nodes"][0]["rect"]),
                 guest=dict(p.tree["nodes"][1]["rect"]),sequence=e["sequence"]+1)
        return b.dispatch_live_header(op,dict(e))

    def test_live_existing_owner_roundtrip(self):
        b,p,e=self.begin_lane()
        first=p.token
        for op in ("probe","releaseLegacy","redockV2","admit","heartbeat"):
            self.assertTrue(self.step(b,p,e,op)["ok"],op)
            self.assertTrue(b.command_frozen.is_set())
        self.assertEqual(p.version,2)
        s=pair_snapshot()
        s["discord"]["rect"]=dict(p.tree["nodes"][1]["rect"])
        self.assertTrue(b.update_native_pair(s))
        self.assertEqual(s["ownedLegacyState"],"TRANSITION")
        b.queue_command("stale")
        self.assertEqual(list(b.immediate_commands),[])
        for op in ("revoke","restoreLegacy"):
            result=self.step(b,p,e,op)
            self.assertTrue(result["ok"],op)
        self.assertTrue(result["legacyReturned"])
        self.assertFalse(b.command_frozen.is_set())
        self.assertIsNone(b.live_header_transport)
        self.assertEqual(p.version,1)
        self.assertNotEqual(p.token,first)
        self.assertTrue(b.update_native_pair(pair_snapshot()))
        self.assertEqual(b.native_pair_ipc.commands,[])

    def test_live_cancel_and_context_loss(self):
        b,p,e=self.begin_lane()
        self.assertTrue(self.step(b,p,e,"probe")["ok"])
        self.assertTrue(self.step(b,p,e,"cancelLegacy")["legacyReturned"])
        e["requestId"]+=1
        self.assertTrue(self.step(b,p,e,"probe")["ok"])
        b.live_header_context_lost.set()
        self.assertFalse(self.step(b,p,e,"releaseLegacy")["ok"])
        s=pair_snapshot()
        self.assertFalse(b.update_native_pair(s))
        self.assertEqual(s["ownedLegacyState"],"HOLD")
        self.assertTrue(b.command_frozen.is_set())
        self.assertEqual(p.moves,0)

    def test_live_queue_single_pending(self):
        b,p,e=self.begin_lane()
        e.update(sequence=1,host=pair_snapshot()["social"]["rect"],
                 guest=pair_snapshot()["discord"]["rect"])
        msg=dict(operation="probe",envelope=e)
        self.assertTrue(b.enqueue_live_header(msg))
        self.assertFalse(b.enqueue_live_header(msg))
        self.assertEqual(len(b.live_header_pending),1)
        self.assertIsNone(b.live_header_transport)


class LiveHeaderQmlContracts(unittest.TestCase):
    def test_production_activation_uses_existing_helper_and_default(self):
        q=(ROOT/"widgets/messanger/MessagingW.qml").read_text()
        self.assertIn('Quickshell.env("POST_APOLLO_SOCIAL_HEADER") !== "0"',q)
        self.assertIn('HEADER // UPDATE SWAYPX',q)
        self.assertIn('HEADER // WAYLAND REQUIRED',q)
        self.assertIn('HEADER // HOLD',q)
        self.assertIn('messagingWindow.discordSelected ? messagingWindow.externalHeaderStatus',q)
        self.assertIn('packet.event === "headerOwnerReply"',q)
        self.assertIn('headerOwner.reply(packet)',q)
        self.assertIn('headerOwner.begin(s)',q)
        self.assertIn('headerOwner.requestHeartbeat()',q)
        self.assertIn('headerOwner.layout.state === "V2"',q)
        self.assertIn('if (headerBusy) return;',q)
        self.assertIn('messagingWindow.externalHeaderVisible ? 56 : 0',q)
        self.assertNotIn('"--owner-session"',q)
    def test_context_actions_defer_before_mutation(self):
        q=(ROOT/"widgets/messanger/MessagingW.qml").read_text()
        selector=(ROOT/"widgets/messanger/AppSelector.qml").read_text()
        self.assertIn('if (afterHeader(function() { messagingWindow.activateApp',q)
        self.assertIn('function requestSocialClose()',q)
        self.assertIn('headerOwner.leave()',q)
        self.assertIn('companionTransitionGuard(function()',selector)
        for name in ("settings","phone","publisher"):
            self.assertIn('onTriggered: appSelector.toggleCompanion("'+name+'")',selector)


if __name__=="__main__":
    unittest.main()
