"""Universal Hi-Fi controller v0: separate browser, selection, load and session.

No Qt, Quickshell or PulseAudio dependencies. Internet catalog is opt-in.
Adapters are supplied at construction; the controller owns routing decisions.
"""
from __future__ import annotations

from typing import Any
from uuid import uuid4

from dedicated_hifi_gain import DedicatedHifiGain, HifiGainError

from headless_mpd import LocalMpdSource, MediaBackendError, MpdBackend
from youtube_catalog import YouTubeCatalogSource
from media_intent_store import IntentStore
from mpd_audio_probe import MpdAudioEvidenceProbe
from direct_stream_source import DirectHttpsStreamSource
from radio_browser_catalog import RadioBrowserCatalogSource, validate_browse_client


class MediaController:
    protocol_version = 1

    def __init__(self, backend: MpdBackend | None = None,
                 intent_store: IntentStore | None = None, radio_relay=None, *,
                 dedicated_gain: DedicatedHifiGain | None = None):
        self.dedicated_gain = dedicated_gain
        self.dedicated_gain_epoch = uuid4().hex if dedicated_gain is not None else None
        mpd = backend if backend is not None else MpdBackend()
        if radio_relay is not None:
            mpd.radio_relay = radio_relay
        self.backends = {mpd.id: mpd}
        local = LocalMpdSource(mpd)
        youtube = YouTubeCatalogSource()
        stream = DirectHttpsStreamSource(mpd)
        radio = RadioBrowserCatalogSource(relay=radio_relay)
        self.sources = {local.id: local, youtube.id: youtube, stream.id: stream,
                        radio.id: radio}
        self.audio_probe = MpdAudioEvidenceProbe(mpd)
        self.browse_context: dict[str, Any] | None = None
        self.selection: dict[str, Any] | None = None
        # Optional source-scoped radio clients; default Hi-Fi remains legacy.
        self.browse_contexts: dict[str, dict[str, Any]] = {}
        self.scoped_selections: dict[str, dict[str, Any]] = {}
        self.loaded: dict[str, Any] | None = None
        # In-memory only: restored or client-scoped loads never acquire this custody.
        self._deck_radio_cue: tuple[MpdBackend, dict[str, Any]] | None = None
        self.active_backend: str | None = None
        self.owned_active_id: str | None = None
        # Ownership belongs to the playing queue entry, not the next cassette.
        self.owned_active: dict[str, Any] | None = None
        self._radio_stage: dict[str, Any] | None = None
        self.generation = 0
        self.owner_epoch = uuid4().hex
        self.intent_store = intent_store
        self.persistence_error: str | None = None
        if intent_store is not None:
            self._restore_intent()

    def _save_intent(self) -> None:
        if self.intent_store is None:
            return
        try:
            # A session relay URL vanishes on service restart. Do not persist
            # an unusable loaded radio stream or accidentally adopt playback.
            durable = (None if self.loaded and
                       (self.loaded["ref"]["source"] == "radio-browser" or self.loaded.get("cueUri"))
                       else self.loaded)
            self.intent_store.save(self.selection, durable)
            self.persistence_error = None
        except (OSError, ValueError, PermissionError, UnicodeError):
            # The MPD mutation may already have happened; never falsely report
            # playback failure just because a subsequent state save failed.
            self.persistence_error = "STATE_SAVE_FAILED"

    def _restore_intent(self) -> None:
        try:
            saved = self.intent_store.load()
        except (OSError, ValueError, PermissionError, UnicodeError):
            self.persistence_error = "STATE_LOAD_FAILED"
            return
        self.selection = saved.get("selection")
        pending = saved.get("loaded")
        # Never adopt control of the currently playing MPD song. A saved queue
        # ID is only usable when it still matches the exact saved library URI.
        if pending:
            try:
                matches = [x for x in self.backends["mpd"].queue()
                           if str(x.get("queueId")) == pending["queueId"]
                           and x.get("ref") == pending["ref"]]
            except MediaBackendError:
                matches = []
            if len(matches) == 1:
                self.loaded = {"ref": pending["ref"], "item": matches[0],
                               "backend": "mpd", "queueId": pending["queueId"]}
                self.active_backend = "mpd"
        self.owned_active_id = None
        self.owned_active = None
        if self.selection or self.loaded:
            self._advance()

    def _queue_matches(self, backend: MpdBackend, entry: dict[str, Any]) -> bool:
        target_id, target_ref = entry["queueId"], entry["ref"]
        if target_ref.get("source") == "radio-browser" or entry.get("cueUri") is not None:
            uri = entry.get("cueUri")
            return bool(uri and getattr(backend, "radio_relay", None)
                        and backend.radio_relay.owns(uri)
                        and any(str(x.get("queueId")) == target_id
                                and x.get("ref", {}).get("id") == uri
                                for x in backend.queue()))
        return any(str(x.get("queueId")) == target_id
                   and x.get("ref") == target_ref for x in backend.queue())

    def _verify_loaded_queue(self) -> MpdBackend:
        backend = self._bound_backend()
        assert self.loaded is not None
        if not self._queue_matches(backend, self.loaded):
            self.loaded = None
            if self.owned_active_id is None:
                self.active_backend = None
            self._save_intent()
            self._advance()
            raise MediaBackendError("LOADED_TRACK_STALE",
                                    "Saved MPD queue item disappeared or changed")
        return backend

    def _advance(self) -> None:
        self.generation += 1

    def _source(self, source_id: Any) -> Any:
        if not isinstance(source_id, str) or source_id not in self.sources:
            raise MediaBackendError("UNKNOWN_SOURCE", "Source not registered")
        return self.sources[source_id]

    def _media_ref(self, value: Any) -> dict[str, str]:
        if not isinstance(value, dict):
            raise MediaBackendError("INVALID_REF", "Expected a media reference object")
        self._source(value.get("source"))
        return value

    def _backend_for(self, prepared: dict[str, Any]) -> MpdBackend:
        eligible = [
            backend for backend in self.backends.values()
            if prepared.get("requiredKind", "") in getattr(
                backend, "required_kinds", (backend.required_kind,))
            and backend.probe()["available"]
        ]
        if not eligible:
            raise MediaBackendError("NO_COMPATIBLE_BACKEND", "No available backend can cue this source")
        if len(eligible) != 1:
            raise MediaBackendError("AMBIGUOUS_BACKEND", "Backend selection needs an explicit override")
        return eligible[0]

    def _bound_backend(self) -> MpdBackend:
        if self.active_backend not in self.backends:
            raise MediaBackendError("NO_LOADED_MEDIA", "Load a track before controlling playback")
        return self.backends[self.active_backend]

    def _verify_current_ownership(self) -> MpdBackend:
        backend = self._bound_backend()
        if self.owned_active_id is None or self.owned_active is None:
            raise MediaBackendError("NO_OWNED_PLAYBACK", "Start playback through this controller first")
        current = backend.observe()["current"]
        current_id = str(current["queueId"]) if current and current.get("queueId") else None
        if current_id != self.owned_active_id:
            self.owned_active_id = None
            self.owned_active = None
            self._advance()
            raise MediaBackendError("PLAYBACK_CHANGED_EXTERNALLY",
                                    "MPD's current track changed outside this controller")
        if not self._queue_matches(backend, self.owned_active):
            self.owned_active_id = None
            self.owned_active = None
            self._advance()
            raise MediaBackendError("OWNED_TRACK_STALE",
                                    "The active MPD queue entry changed")
        return backend

    def _session(self) -> dict[str, Any]:
        if not self.active_backend:
            return {"backend": None, "state": "unloaded", "observed": True,
                    "current": None, "ownedByController": False}
        try:
            result = self._bound_backend().observe()
            current = result.get("current")
            current_id = str(current["queueId"]) if current and current.get("queueId") else None
            # Observing a mismatch invalidates ownership but never modifies MPD.
            if self.owned_active_id is not None and current_id != self.owned_active_id:
                self.owned_active_id = None
                self.owned_active = None
                self._advance()
            result["ownedByController"] = (
                self.owned_active_id is not None and current_id == self.owned_active_id
            )
            return result
        except MediaBackendError as exc:
            return {"backend": self.active_backend, "state": "unavailable",
                    "observed": False, "reason": exc.reason,
                    "ownedByController": False, "current": None}

    def _loaded_radio_health(self) -> dict[str, Any] | None:
        return self._radio_health(self.loaded)

    def _radio_health(self, entry: dict[str, Any] | None) -> dict[str, Any] | None:
        if (not entry or entry.get("stageId")
                or (entry.get("ref", {}).get("source") != "radio-browser" and not entry.get("cueUri"))):
            return None
        relay = getattr(self.backends["mpd"], "radio_relay", None)
        observe = getattr(relay, "health", None)
        if not callable(observe):
            return {"state": "unknown", "bytesReceived": 0, "errorCode": None}
        return observe(entry.get("cueUri"))

    def _playing_deck_radio(self, session: dict[str, Any]) -> dict[str, Any]:
        # The pending station can differ from the audible one. Never expose
        # a competing stream or claim a route if the existing readback failed.
        entry = self.owned_active
        if (self.dedicated_gain is None or not entry or not entry.get("cueUri")
                or not session.get("observed") or not session.get("ownedByController")
                or session.get("state") not in ("play", "pause")):
            return {}
        return {"playing": {key: entry[key] for key in ("queueId", "ref", "item", "backend")},
                "playingRadioHealth": self._radio_health(entry)}

    def _client(self, args: dict[str, Any]) -> str:
        return validate_browse_client(args.get("client", "default"))

    def _selection_for(self, client: str) -> dict[str, Any] | None:
        return self.selection if client == "default" else self.scoped_selections.get(client)

    def _source_for_client(self, ref: dict[str, str], client: str) -> Any:
        source = self._source(ref["source"])
        if client != "default" and source.id != "radio-browser":
            raise MediaBackendError("UNSUPPORTED",
                                    "Scoped operations require Radio Browser")
        return source

    def _shared_deck_radio_playback(self, client: str, session: dict[str, Any]) -> dict[str, Any]:
        # Only the live in-memory default-client cue can establish this
        # provenance. Persisted intents and Weather's scoped client cannot.
        cue = self._deck_radio_cue
        if (client != "default" or self.dedicated_gain is not None or cue is None
                or not session.get("observed") or not session.get("ownedByController")
                or session.get("state") not in ("play", "pause")):
            return {}
        backend, loaded = cue
        current = session.get("current") or {}
        ref = loaded.get("ref") or {}
        uri = loaded.get("cueUri")
        queue_id = loaded.get("queueId")
        relay = getattr(backend, "radio_relay", None)
        if (self.loaded is not loaded or self.active_backend != backend.id
                or self.backends.get(backend.id) is not backend
                or ref.get("source") != "radio-browser" or not queue_id
                or str(current.get("queueId")) != str(queue_id)
                or (current.get("ref") or {}).get("id") != uri
                or not uri or relay is None or not relay.owns(uri)):
            return {}
        return {"sharedDeckRadioPlayback": {"ref": ref, "queueId": queue_id}}

    def snapshot(self, client: str = "default") -> dict[str, Any]:
        client = validate_browse_client(client)
        session = self._session()
        return {
            "ownerEpoch": self.owner_epoch,
            "generation": self.generation,
            "persistence": {"enabled": self.intent_store is not None,
                            "error": self.persistence_error},
            "sources": [source.describe() for source in self.sources.values()],
            "browse": (self.browse_context if client == "default"
                       else self.browse_contexts.get(client)),
            "selection": self._selection_for(client),
            "loaded": self.loaded,
            "session": session,
            **self._playing_deck_radio(session),
            **self._shared_deck_radio_playback(client, session),
            "radioHealth": self._loaded_radio_health(),
            "visualization": {"mode": "desktop", "playerAvailable": False},
            "audio": {"playerVolume": "unavailable", "playerCava": "unavailable"},
        }

    def _stage_deck_radio(self, source, ref: dict[str, Any], *, favorite: bool = False) -> dict[str, Any]:
        # The dedicated Deck path stages only validated intent. No relay is
        # allocated and no MPD item exists until the separate PLAY command.
        record = source.resolve_favorite(ref) if favorite else None
        item = record[0] if record else source.inspect(ref, client="default")
        backend = self._backend_for({"requiredKind": "mpd-guarded-radio"})
        old = self._radio_stage
        if (old and old["backend"] is backend and old["loaded"]["ref"] == item["ref"]
                and (not favorite or old.get("favoriteRecord") == record)):
            if self.loaded is not old["loaded"]:
                self.loaded = old["loaded"]
                self.active_backend = backend.id
                self._advance()
            return {"loaded": self.loaded, "autoplay": False, "commandIssued": True,
                    "reusedStage": True, "session": self._session()}
        if old and (old.get("cue") or old.get("cueUncertain")):
            raise MediaBackendError("RADIO_PLAY_PENDING",
                                    "Previous PLAY may already have queued this station; no new cue was added")
        loaded = {"ref": item["ref"], "item": item, "backend": backend.id,
                  "queueId": None, "stageId": uuid4().hex}
        self._radio_stage = {"backend": backend, "loaded": loaded, "favoriteRecord": record}
        self.loaded = loaded
        self.active_backend = backend.id
        self._advance()
        return {"loaded": loaded, "autoplay": False, "commandIssued": True,
                "session": self._session()}

    def _play_deck_radio_stage(self, expected) -> dict[str, Any]:
        stage = self._radio_stage
        if stage is None or self.loaded is not stage["loaded"]:
            raise MediaBackendError("RADIO_STAGE_CHANGED", "The staged Deck station is no longer current")
        loaded = stage["loaded"]
        identity = {"stageId": loaded["stageId"], "ref": loaded["ref"]}
        if expected is not None and expected != identity:
            raise MediaBackendError("RADIO_STAGE_CHANGED", "The staged Deck station changed before PLAY")
        backend = stage["backend"]
        if self.backends.get(loaded["backend"]) is not backend:
            raise MediaBackendError("RADIO_STAGE_CHANGED", "The staged Deck backend changed before PLAY")
        if stage.get("cueUncertain"):
            raise MediaBackendError("RADIO_CUE_OUTCOME_UNKNOWN",
                                    "Previous PLAY could have queued a station; no duplicate was added")
        cue = stage.get("cue")
        if cue is None:
            source = self.sources["radio-browser"]
            prepared = (source.prepare_favorite(stage["favoriteRecord"]) if stage.get("favoriteRecord")
                        else source.prepare(loaded["ref"], client="default"))
            try:
                queue_id = backend.cue(prepared)
            except MediaBackendError as exc:
                # A rejected MPD command did not add a song. A lost reply
                # cannot prove that addid failed and must never be retried.
                if exc.code not in ("BACKEND_REJECTED", "INVALID_REF", "UNSUPPORTED"):
                    stage["cueUncertain"] = True
                    self._advance()
                raise
            cue = {"ref": loaded["ref"], "item": loaded["item"], "backend": backend.id,
                   "queueId": queue_id, "cueUri": prepared["uri"]}
            stage["cue"] = cue
        if not self._queue_matches(backend, cue):
            raise MediaBackendError("RADIO_CUE_UNVERIFIED",
                                    "Prepared Deck station disappeared or changed; no duplicate was queued")
        backend.play_id(cue["queueId"])
        current = backend.observe().get("current")
        if not current or str(current.get("queueId")) != cue["queueId"]:
            raise MediaBackendError("PLAY_NOT_CONFIRMED", "MPD did not confirm the staged station")
        self.loaded = cue
        self._radio_stage = None
        self.owned_active_id = cue["queueId"]
        self.owned_active = cue.copy()
        self._advance()
        return {"commandIssued": True, "session": self._session()}

    def dispatch(self, op: str, args: dict[str, Any] | None = None) -> dict[str, Any]:
        if args is None:
            args = {}
        if not isinstance(op, str) or not isinstance(args, dict):
            raise MediaBackendError("INVALID_REQUEST", "Expected operation and arguments object")

        optical = args.get("opticalSeat") is True
        if "opticalSeat" in args and (not optical or self.dedicated_gain is None
                or op not in ("load", "play", "pause", "stop", "seek_relative")
                or "expectedController" not in args):
            raise MediaBackendError("OPTICAL_OWNER_REQUIRED", "An exact owned Library controller is required")
        expected = args.get("expectedController")
        if "expectedController" in args:
            if ((not optical and op not in ("search", "inspect", "select", "load", "play", "queue_play"))
                    or not isinstance(expected, dict)
                    or set(expected) != {"ownerEpoch", "generation"}
                    or expected["ownerEpoch"] != self.owner_epoch
                    or type(expected["generation"]) is not int
                    or expected["generation"] != self.generation):
                raise MediaBackendError("STALE_CONTROLLER", "Controller changed since the request")
            args = {key: val for key, val in args.items() if key != "expectedController"}

        if optical:
            target = args.get("expectedLoaded")
            if op != "load" and (not isinstance(target, dict)
                    or set(target) != {"queueId", "ref"}
                    or not isinstance(target["queueId"], str) or not target["queueId"].isdecimal()):
                raise MediaBackendError("OPTICAL_TARGET_REQUIRED", "An exact seated disc queue entry is required")
            ref = self._media_ref(args.get("ref") if op == "load" else target["ref"])
            uri = ref.get("id")
            if (ref.get("source") != "local-mpd" or ref.get("kind") != "track" or not isinstance(uri, str)
                    or "://" in uri or ".." in uri.split("/")
                    or not uri.lower().endswith((".wav", ".mp3", ".flac", ".ogg", ".oga"))):
                raise MediaBackendError("OPTICAL_TRACK_REQUIRED", "Choose an indexed local MP3, FLAC, WAV or Ogg for Optical")
            if op == "load" and args.get("autoplay", False) is not False:
                raise MediaBackendError("OPTICAL_SEAT_IS_SILENT", "Press Hi-Fi Play after seating")
            if op in ("load", "play"):
                session = self.backends["mpd"].observe()
                state = session.get("state")
                own = self.owned_active
                is_seated_playback = (op == "play" and own and own.get("queueId") == target["queueId"]
                    and own.get("ref") == ref and str((session.get("current") or {}).get("queueId", "")) == target["queueId"])
                if state not in ("stop", "unloaded") and not (state in ("play", "pause") and is_seated_playback):
                    raise MediaBackendError("OPTICAL_LIBRARY_BUSY", "Stop the active Library track before switching")
                if op == "load" and "expectedLoaded" in args:
                    # The parked physical disc owns the exact current cue.
                    # Reinsert is a read-only acknowledgment, never a second addid.
                    loaded = self.loaded
                    backend = self.backends["mpd"]
                    if (not isinstance(target, dict) or set(target) != {"queueId", "ref"}
                            or type(target["queueId"]) is not str or not target["queueId"].isdecimal()
                            or target["ref"] != ref or not loaded or loaded.get("ref") != ref
                            or loaded.get("queueId") != target["queueId"] or self.active_backend != backend.id
                            or not self._queue_matches(backend, loaded)):
                        raise MediaBackendError("STALE_OPTICAL_CUE", "The parked disc no longer owns that exact Optical cue")
                    self._source_for_client(ref,self._client(args)).inspect(ref)
                    return {"loaded": loaded, "autoplay": False, "commandIssued": True,
                            "reusedCue": True, "session": self._session()}
            else:
                own = self.owned_active
                if not own or own.get("queueId") != target["queueId"] or own.get("ref") != ref:
                    raise MediaBackendError("STALE_OPTICAL_PLAYBACK", "The seated disc is not the active player item")
        elif op != "play" and "expectedLoaded" in args:
            raise MediaBackendError("OPTICAL_OWNER_REQUIRED", "Exact non-PLAY controls require Optical")

        if op == "health":
            return {"api": self.protocol_version, "ready": True,
                    "backend": self.backends["mpd"].probe()}
        if op == "sources":
            return {"sources": [source.describe() for source in self.sources.values()]}
        if op == "snapshot":
            return self.snapshot(self._client(args))
        if op in ("hifi_gain_read", "hifi_gain_set"):
            if self.dedicated_gain is None:
                raise MediaBackendError("UNAVAILABLE", "Dedicated Hi-Fi owner unavailable")
            try:
                if op == "hifi_gain_read" and not args:
                    volume = self.dedicated_gain.read()
                elif (op == "hifi_gain_set" and set(args) == {"epoch", "percent"}
                      and args["epoch"] == self.dedicated_gain_epoch):
                    volume = self.dedicated_gain.set_percent(args["percent"])
                else:
                    raise MediaBackendError("STALE_OWNER", "Review dedicated Hi-Fi owner again")
            except HifiGainError:
                raise MediaBackendError("UNAVAILABLE", "Dedicated Hi-Fi gain was not confirmed") from None
            return {"epoch": self.dedicated_gain_epoch, "percent": volume}
        if op == "audio_evidence":
            return self.audio_probe.observe()

        if op == "search":
            client = self._client(args)
            source = self._source(args.get("source", "local-mpd"))
            if client != "default" and source.id != "radio-browser":
                raise MediaBackendError("UNSUPPORTED",
                                        "Scoped searches require Radio Browser")
            query = args.get("query")
            cursor = args.get("cursor")
            if not callable(getattr(source, "search", None)):
                raise MediaBackendError("UNSUPPORTED", "Source does not support catalog search")
            if source.id == "radio-browser":
                result = source.search(query, cursor, client=client)
            elif source.id == "youtube":
                result = source.search(query, cursor)
            else:
                if cursor is not None:
                    raise MediaBackendError("PAGINATION_UNSUPPORTED",
                                            "MPD library search is not paginated")
                result = source.search(query)
            # A search updates browsing only. Selection/loaded/MPD stay untouched.
            browse = {"source": source.id, "query": query,
                      "items": result["items"], "truncated": result["truncated"],
                      "totalObserved": result["totalObserved"],
                      "nextCursor": result.get("nextCursor")}
            if client == "default":
                self.browse_context = browse
            else:
                self.browse_contexts[client] = browse
            self._advance()
            return {"browse": browse}

        if op == "list":
            source = self._source(args.get("source"))
            if not hasattr(source, "list"):
                raise MediaBackendError("UNSUPPORTED", "Source cannot list collections")
            result = source.list(args.get("collection"), args.get("cursor"))
            self.browse_context = {"source": source.id, "collection": args.get("collection"),
                                   "items": result["items"], "truncated": result["truncated"],
                                   "totalObserved": result["totalObserved"],
                                   "nextCursor": result.get("nextCursor")}
            self._advance()
            return {"browse": self.browse_context}

        if op == "inspect":
            client = self._client(args)
            ref = self._media_ref(args.get("ref"))
            source = self._source_for_client(ref, client)
            return {"item": (source.inspect(ref, client=client)
                             if source.id == "radio-browser" else source.inspect(ref))}

        if op == "select":
            client = self._client(args)
            ref = self._media_ref(args.get("ref"))
            source = self._source_for_client(ref, client)
            item = (source.inspect(ref, client=client)
                    if source.id == "radio-browser" else source.inspect(ref))
            selected = item["ref"].copy()
            if client == "default":
                self.selection = selected
                self._save_intent()
            else:
                self.scoped_selections[client] = selected
            self._advance()
            return {"selection": selected}

        if op == "load":
            client = self._client(args)
            ref = (args.get("ref") if args.get("ref") is not None
                   else self._selection_for(client))
            ref = self._media_ref(ref)
            source = self._source_for_client(ref, client)
            favorite = args.get("favorite", False)
            if "favorite" in args and (favorite is not True or client != "default"
                                       or source.id != "radio-browser" or args.get("ref") is None
                                       or args.get("autoplay", False) is not False):
                raise MediaBackendError("INVALID_ARGUMENT", "Favorites require explicit non-autoplay Deck Station LOAD")
            if (self.dedicated_gain is not None and client == "default"
                    and source.id == "radio-browser" and args.get("autoplay", False) is False):
                return self._stage_deck_radio(source, ref, favorite=favorite)
            autoplay = args.get("autoplay", False)
            if not isinstance(autoplay, bool):
                raise MediaBackendError("INVALID_ARGUMENT", "autoplay must be boolean")
            # A repeated default Deck LOAD for the exact guarded station can
            # reuse its current cue. Never author a new relay or addid merely
            # to acknowledge the same request; never infer custody from saved
            # state, external queue entries, or the Weather browse client.
            previous = self._deck_radio_cue
            if (not autoplay and client == "default" and previous is not None
                    and self.loaded is previous[1] and self.loaded["ref"] == ref
                    and self.active_backend == previous[0].id
                    and self.backends.get(self.active_backend) is previous[0]):
                if favorite:
                    source.resolve_favorite(ref)
                elif source.id == "radio-browser":
                    source.inspect(ref, client=client)
                else:
                    source.inspect(ref)
                if not self._queue_matches(previous[0], self.loaded):
                    raise MediaBackendError("LOAD_CUE_UNVERIFIED",
                                            "Existing Deck radio cue no longer matches; no duplicate queued")
                # Preserve the v1 LOAD acknowledgement used by Quickshell.
                # This accepted command is backed by an MPD queue read, not a
                # second addid, transport call, or change of active ownership.
                return {"loaded": self.loaded, "autoplay": False,
                        "commandIssued": True, "reusedCue": True, "session": self._session()}
            prepared = (source.prepare_favorite(source.resolve_favorite(ref)) if favorite
                        else source.prepare(ref, client=client)
                        if source.id == "radio-browser" else source.prepare(ref))
            backend = self._backend_for(prepared)
            # Cue is only an addid: it does not call playid or interrupt MPD.
            queue_id = backend.cue(prepared)
            if not self._radio_stage or not (self._radio_stage.get("cue") or self._radio_stage.get("cueUncertain")):
                self._radio_stage = None
            self.loaded = {"ref": prepared["item"]["ref"], "item": prepared["item"],
                           "backend": backend.id, "queueId": queue_id}
            if prepared["requiredKind"] == "mpd-guarded-radio":
                self.loaded["cueUri"] = prepared["uri"]
            self._deck_radio_cue = ((backend, self.loaded) if client == "default"
                                    and prepared["requiredKind"] == "mpd-guarded-radio" else None)
            self.active_backend = backend.id
            # A queued cassette must not revoke ownership of the station
            # still playing. PLAY performs the actual ownership transfer.
            self._advance()
            self._save_intent()
            if autoplay:
                backend.play_id(queue_id)
                current = backend.observe().get("current")
                if not current or str(current.get("queueId")) != queue_id:
                    raise MediaBackendError("PLAY_NOT_CONFIRMED",
                                            "MPD did not confirm the queued station")
                self.owned_active_id = queue_id
                self.owned_active = self.loaded.copy()
                self._advance()
            return {"loaded": self.loaded, "autoplay": autoplay,
                    "commandIssued": True, "session": self._session()}

        if op == "queue":
            backend = self.backends["mpd"]
            return {"items": backend.queue()}

        if op == "queue_play":
            # A queue row is an explicit play choice, not a load or a
            # request to re-add a file. It cannot target a URL or relay token.
            if expected is None or set(args) != {"queueId", "ref"}:
                raise MediaBackendError("STALE_CONTROLLER", "Refresh the queue before playing a row")
            queue_id = args["queueId"]
            ref = self._media_ref(args["ref"])
            if (ref["source"] != "local-mpd" or ref["kind"] != "track"
                    or "://" in ref["id"] or not isinstance(queue_id, str) or not queue_id.isdecimal()):
                raise MediaBackendError("INVALID_REF", "Only local music queue entries can be played here")
            backend = self.backends["mpd"]
            current = backend.observe()
            current_ref = (current.get("current") or {}).get("ref") or {}
            if (self.dedicated_gain is None and current.get("state") in ("play", "pause")
                    and "://" in str(current_ref.get("id", ""))):
                raise MediaBackendError("SHARED_STREAM_ACTIVE", "The shared player is using a live stream")
            matches = [item for item in backend.queue()
                       if str(item.get("queueId")) == queue_id and item.get("ref") == ref]
            if len(matches) != 1:
                raise MediaBackendError("QUEUE_ITEM_CHANGED", "That queue entry changed; refresh the queue")
            backend.play_id(queue_id)
            verified = backend.observe()
            now = verified.get("current") or {}
            if (verified.get("state") != "play" or str(now.get("queueId")) != queue_id
                    or now.get("ref") != ref):
                raise MediaBackendError("PLAY_NOT_CONFIRMED", "MPD did not confirm the chosen queue item")
            entry = {"ref": ref, "item": matches[0], "backend": "mpd", "queueId": queue_id}
            self.loaded = entry
            self.active_backend = "mpd"
            self.owned_active_id = queue_id
            self.owned_active = entry
            self._radio_stage = None
            self._deck_radio_cue = None
            self._save_intent()
            self._advance()
            return {"loaded": entry, "commandIssued": True, "session": self._session()}

        if op == "queue_add":
            client = self._client(args)
            ref = self._media_ref(args.get("ref"))
            source = self._source_for_client(ref, client)
            prepared = (source.prepare(ref, client=client)
                        if source.id == "radio-browser" else source.prepare(ref))
            backend = self._backend_for(prepared)
            queue_id = backend.cue(prepared)
            self._advance()
            return {"queueId": queue_id, "ref": prepared["item"]["ref"],
                    "commandIssued": True}

        if op == "queue_remove":
            queue_id = args.get("queueId")
            if not isinstance(queue_id, str) or not queue_id.isdecimal():
                raise MediaBackendError("INVALID_ARGUMENT", "Valid queueId string required")
            current = self.backends["mpd"].observe().get("current")
            active_id = str(current["queueId"]) if current and current.get("queueId") else None
            if queue_id == active_id:
                raise MediaBackendError("ACTIVE_TRACK", "Cannot remove the current MPD track")
            self.backends["mpd"].remove(queue_id)
            if self.loaded and queue_id == self.loaded["queueId"]:
                self.loaded = None
                if self.owned_active_id is None:
                    self.active_backend = None
                self._save_intent()
            self._advance()
            return {"removed": queue_id, "commandIssued": True}

        if op == "play" and self._radio_stage is not None and self.loaded is self._radio_stage["loaded"]:
            return self._play_deck_radio_stage(args.get("expectedLoaded"))
        if op == "play" and isinstance(args.get("expectedLoaded"), dict) and "stageId" in args["expectedLoaded"]:
            raise MediaBackendError("RADIO_STAGE_CHANGED", "No exact staged Deck station remains")
        if op == "play":
            if "expectedLoaded" in args:
                loaded = args["expectedLoaded"]
                if (not isinstance(loaded, dict)
                        or set(loaded) != {"queueId", "ref"}
                        or self.loaded is None
                        or loaded["queueId"] != self.loaded["queueId"]
                        or loaded["ref"] != self.loaded["ref"]):
                    raise MediaBackendError("STALE_LOADED_MEDIA", "Loaded media changed since PLAY was requested")
            if not self.loaded:
                raise MediaBackendError("NO_LOADED_MEDIA", "Select and load music first")
            backend = self._verify_loaded_queue()
            target = self.loaded.copy()
            backend.play_id(target["queueId"])
            current = backend.observe().get("current")
            if not current or str(current.get("queueId")) != target["queueId"]:
                # Never claim transfer unless MPD reports the requested ID.
                raise MediaBackendError("PLAY_NOT_CONFIRMED",
                                        "MPD did not confirm the loaded station")
            self.owned_active_id = target["queueId"]
            self.owned_active = target
            self._advance()
            return {"commandIssued": True, "session": self._session()}

        if op in ("pause", "stop", "next", "previous", "seek_relative"):
            backend = self._verify_current_ownership()
            seconds = args.get("seconds") if op == "seek_relative" else None
            if op == "seek_relative" and (isinstance(seconds, bool)
                                           or not isinstance(seconds, int)):
                raise MediaBackendError("INVALID_ARGUMENT", "Integer seconds required")
            backend.transport(op, seconds)
            if op in ("next", "previous"):
                observed = backend.observe()
                current = observed.get("current")
                # NEXT/PREVIOUS move beyond the explicitly owned station.
                # Never adopt a different queue entry without a fresh PLAY.
                self.owned_active_id = None
                self.owned_active = None
            if op == "stop":
                # Preserve loaded cassette while relinquishing live playback.
                self.owned_active_id = None
                self.owned_active = None
            self._advance()
            return {"commandIssued": True, "session": self._session()}

        if op == "set_player_volume" or op == "set_visualization_mode":
            raise MediaBackendError("UNAVAILABLE",
                                    "Player-only audio routing/visualizer not verified")

        raise MediaBackendError("UNKNOWN_OPERATION", "Unknown operation: " + op)

    def request(self, request: Any) -> dict[str, Any]:
        request_id = request.get("id") if isinstance(request, dict) else None
        try:
            if not isinstance(request, dict) or request.get("version") != self.protocol_version:
                raise MediaBackendError("INVALID_REQUEST", "Expected version 1 JSON object")
            result = self.dispatch(request.get("op"), request.get("args", {}))
            return {"version": self.protocol_version, "id": request_id, "ok": True,
                    "result": result, "error": None, "generation": self.generation,
                    "ownerEpoch": self.owner_epoch}
        except MediaBackendError as exc:
            return {"version": self.protocol_version, "id": request_id, "ok": False,
                    "result": None, "error": {"code": exc.code, "reason": exc.reason},
                    "generation": self.generation}
        except (TypeError, ValueError, KeyError) as exc:
            return {"version": self.protocol_version, "id": request_id, "ok": False,
                    "result": None, "error": {"code": "INVALID_REQUEST",
                                             "reason": str(exc)[:250]},
                    "generation": self.generation}
