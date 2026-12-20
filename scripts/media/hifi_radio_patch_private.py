"""Isolated Hi-Fi Radio -> Receiver -> PX-6 RAD proof. Never used by the live owner."""
from dedicated_hifi_gain import DECK_RADIO_OUTPUT_NAME
from hifi_deck_out import LibraryDeckOut
from hifi_library_speaker_bridge import PrivateLibrarySpeakerBridge


RADIO_DECK_OUT = "post-apollo-hifi-radio-deck-out"
RADIO_STREAM = "mpd." + DECK_RADIO_OUTPUT_NAME


class PrivateRadioSpeakerBridge(PrivateLibrarySpeakerBridge):
    strip = "rad"


class PrivateRadioDeckOut(LibraryDeckOut):
    """Require both seated endpoint pairs and the current explicit speaker."""
    bus_name = RADIO_DECK_OUT
    stream_name = RADIO_STREAM
    source_socket = "hifi:deck-out"
    send_socket = "receiver:send-2"
    strip_socket = "px6:rad-in"

    def __init__(self, graph, bus, bus_owner, radio_mpd, *, mix, speaker):
        super().__init__(graph, bus, bus_owner, radio_mpd,
                         speaker_bridge=PrivateRadioSpeakerBridge(graph, mix, speaker))
        self.seat = None

    def attach(self, socket_id, ticket):
        if not self.seat or self.seat[1] != socket_id:
            raise ValueError("Seat Radio and the Receiver's RAD send first")
        return super().attach(socket_id, ticket)

    def seat_radio(self, *, source, receiver, send, strip, speaker_serial, ticket):
        if (source != self.source_socket or receiver not in self.names
                or send != self.send_socket or strip != self.strip_socket
                or type(speaker_serial) is not int
                or speaker_serial != self.speaker_bridge.speaker.serial):
            raise ValueError("Seat the exact Radio cord and RAD send to a chosen speaker")
        if self.lease:
            raise ValueError("Unseat the previous Radio cord first")
        self.seat = (source, receiver, send, strip, speaker_serial)
        try:
            self.attach(receiver, ticket)
        except BaseException:
            self.seat = None
            raise

    def unseat_radio(self, ticket):
        return self.release(ticket)

    def unpatch(self, reason="unpatched"):
        super().unpatch(reason)
        self.seat = None
