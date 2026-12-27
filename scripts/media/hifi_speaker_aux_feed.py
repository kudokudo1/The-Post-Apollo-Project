"""Deliberate Library-only speaker/AUX owner; no generic desktop monitor."""
from contextlib import ExitStack
import os
from pathlib import Path
import re
import subprocess
import sys
import time
from uuid import uuid4

from hifi_deck_out import (
    CHANNELS, LINK, NODE, STREAM, Graph, audio_ports, exact, process_client,
    props, publish_owned_audio_output, serial, sink, stop,
)
from hifi_speaker_aux_policy import BUS_NAME, PORT, can_reach, edges

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "audio"))

TAG = "post-apollo.hifi-aux-speaker.link"


class SpeakerAuxFeed:
    """Owner lifetime is the dedicated MPD, not the deck panel.

    Called only after a deliberate invocation with a pinned separate player
    bus and a named, exact speaker. The published export is diagnostic/private
    until a verified consumer and exact physical AUX owner are wired.
    """

    def __init__(self, graph: Graph, provision, player, *, speaker_name, speaker_serial, manifest: Path):
        self.graph = graph
        self.bus, self.bus_owner = provision
        self.player = player
        self.speaker_name = speaker_name
        self.speaker_serial = speaker_serial
        self.manifest = manifest
        self.next_check = 0
        self.speaker_links = self.owned = self.claim = self.epoch = None
        if (not isinstance(speaker_name,str) or not re.fullmatch(r"[a-zA-Z0-9_.:-]{1,160}", speaker_name)
                or type(speaker_serial) is not int or not 0 < speaker_serial < 1 << 64
                or speaker_name.startswith(("post-apollo-", "pa-patch-fixture-", "post_apollo_"))):
            raise ValueError("Choose a distinct explicit Hi-Fi speaker")

    def close(self):
        if self.claim:
            self.claim.close()
            self.claim = self.epoch = None
        stop(self.speaker_links)
        self.speaker_links = self.owned = None

    def check(self, entries):
        bus = sink(entries,BUS_NAME)
        speaker = exact(entries,lambda n:n["type"]==NODE
                        and props(n).get("node.name")==self.speaker_name
                        and serial(n)==self.speaker_serial and props(n).get("media.class")=="Audio/Sink",
                        "Hi-Fi selected speaker disconnected")
        if (serial(bus)!=serial(self.bus) or bus["id"]!=self.bus["id"]
                or speaker["id"]==bus["id"] or not process_client(entries,bus,self.bus_owner.pid)
                or self.bus_owner.poll() is not None or self.player.poll() is not None):
            raise ValueError("Hi-Fi speaker owner changed")
        streams=[n for n in entries if n["type"]==NODE and props(n).get("node.name")==STREAM
                 and props(n).get("media.class")=="Stream/Output/Audio"
                 and process_client(entries,n,self.player.pid)]
        links=[n for n in entries if n["type"]==LINK and n.get("info")]
        if not streams:
            if any(n["info"]["input-node-id"]==bus["id"] for n in links):
                raise ValueError("Foreign audio into the Library speaker bus")
            return None
        stream=exact(streams,lambda _:True,"Ambiguous Library producer")
        inputs=audio_ports(entries,bus,"in")
        outgoing=audio_ports(entries,stream,"out")
        expected={(outgoing[ch]["id"],inputs[ch]["id"]) for ch in CHANNELS}
        involved=[(n["info"]["output-port-id"],n["info"]["input-port-id"]) for n in links
                  if n["info"]["input-node-id"]==bus["id"] or n["info"]["output-node-id"]==stream["id"]]
        if len(involved)!=2 or set(involved)!=expected:
            if not self.speaker_links and len(involved)<2 and set(involved)<=expected:
                return None
            raise ValueError("Library source is mixed, redirected, or not exactly stereo")
        monitor=audio_ports(entries,bus,"out")
        if not all(props(p).get("port.monitor") is True for p in monitor.values()):
            raise ValueError("Library speaker monitor was replaced")
        target=audio_ports(entries,speaker,"in")
        pairs={(monitor[ch]["id"],target[ch]["id"]) for ch in CHANNELS}
        written=[n for n in links if n["info"]["output-node-id"]==bus["id"]]
        if can_reach(edges(entries),speaker["id"],bus["id"]):
            raise ValueError("Library speaker feedback")
        aux = [n for n in written if props(n).get(TAG) != self.owned]
        if aux and self.epoch:
            # Accept only the exact live PX-6 lease, not a copied/foreign tag,
            # a generic monitor reader, or an arbitrary second destination.
            from px6_patch_input import TAG as PATCH_TAG, exact_links, plan
            token = props(aux[0]).get(PATCH_TAG)
            if not isinstance(token, str) or not re.fullmatch(r"[a-f0-9]{32}", token) or len(aux) != 2:
                raise ValueError("Unverified PX-6 AUX consumer")
            observed = {(n["info"]["output-port-id"], n["info"]["input-port-id"]) for n in aux}
            # Accept only either exact authorized stereo or tip-mono map.
            # Never permit an arbitrary fanout or foreign link process.
            def matches(mode):
                route = plan(entries, PORT, self.epoch, mode=mode)
                return route.source == bus["id"] and observed == set(route.pairs) and exact_links(entries, route, token)
            if not any(matches(mode) for mode in ("stereo", "mono")):
                from px6_patch_split import exact_split
                try:
                    route=plan(entries,PORT,self.epoch,mode="stereo")
                    capture,_,_=exact_split(entries,route,token)
                    incoming=audio_ports(entries,capture,"in")
                    expected={(monitor[ch]["id"],incoming[ch]["id"]) for ch in CHANNELS}
                    if route.source!=bus["id"] or observed!=expected:
                        raise ValueError("Unverified PX-6 split AUX")
                except (RuntimeError,ValueError):
                    raise ValueError("Unverified PX-6 AUX consumer")
            written = [n for n in written if n not in aux]
        written_pairs={(n["info"]["output-port-id"],n["info"]["input-port-id"]) for n in written}
        if written and (len(written)!=len(written_pairs) or not self.owned
                or any(props(n).get(TAG)!=self.owned for n in written) or not written_pairs<=pairs):
            raise ValueError("There is already another Library speaker-bus send")
        return bus,speaker,monitor,target,written_pairs==pairs

    def tick(self, force=False):
        if not force and time.monotonic()<self.next_check:
            return
        self.next_check=time.monotonic()+.25
        try:
            result=self.check(self.graph.snapshot())
            if result is None:
                self.close()
                return
            bus,speaker,monitor,target,verified=result
            if self.speaker_links:
                if self.speaker_links.poll() is not None or not verified:
                    raise ValueError("Library speaker link lost")
                return
            self.owned=uuid4().hex
            self.speaker_links=self.graph.cli([
                f"create-link {bus['id']} {monitor[ch]['id']} {speaker['id']} {target[ch]['id']} "
                f"{{ object.linger=false {TAG}={self.owned} }}" for ch in CHANNELS
            ])
            deadline=time.monotonic()+.8
            while time.monotonic()<deadline and self.speaker_links.poll() is None:
                result=self.check(self.graph.snapshot())
                if result and result[-1]:
                    claim=ExitStack()
                    self.epoch = claim.enter_context(publish_owned_audio_output(
                        self.manifest, PORT, bus, selected_speaker=self.speaker_serial))
                    self.claim=claim
                    return
                time.sleep(.035)
            raise ValueError("Did not verify selected Library speaker")
        except (OSError,ValueError,RuntimeError,KeyError,subprocess.SubprocessError):
            self.close()
