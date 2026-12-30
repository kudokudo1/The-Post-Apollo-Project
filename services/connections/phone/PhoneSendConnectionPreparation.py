"""Actual Connections consumer preparation from the existing Identity owner.

Host-only, no CLI, socket, provider IO, signer, OAuth or grant store. Carries
the actual active signed-identity lifetime binding and exact PHONE original
commitment to the future protected Connections issuer. No caller-supplied
principal, session, root, grant, line attestation or transport becomes trusted.
Current BlueFerry MAP observes a paired profile, not verified line ownership;
C2a remains closed and no C3e/C5 production PHONE issuer is connected.
"""
from dataclasses import dataclass, field

from desktop_host_lifecycle_v0 import DesktopHostLifecycle
from desktop_session_host_v0 import PrivateConnectionIdentity
from BlueFerryHostReplyPort import OriginalReply, original_commitment, valid_original

PROVIDER = "blueferry-phone"
CONSUMER = "social-phone"
OPERATION = "messages.send"


@dataclass(frozen=True, slots=True, repr=False)
class PrivatePhoneSendPreparation:
    """Private handoff only. Not signed or provider proof; never IPC or UI."""
    identity: PrivateConnectionIdentity = field(repr=False)
    operation_id: str
    profile_id: str
    candidate_line_id: str
    original_sha256: str


class PhoneSendConnectionPreparation:
    """Bind an original to existing sign-in, without inventing consent.

    Construction with actual host object, not a UI display snapshot, matters.
    This is no process boundary: the separately authenticated installed owner
    must hold this object and obtain the exact provider/line binding, C3e/C5
    one-use consent, revocation serialisation and durable reservation.
    """

    def __init__(self, identity_host: DesktopHostLifecycle):
        if type(identity_host) is not DesktopHostLifecycle:
            raise ValueError("existing Identity host required")
        self._host = identity_host

    def status(self):
        return {
            "provider": PROVIDER, "consumer": CONSUMER, "operation": OPERATION,
            "state": ("VERIFIED_LINE_AND_SEND_CONSENT_REQUIRED"
                      if self._host.private_connections_identity() is not None
                      else "CANONICAL_PRINCIPAL_OR_ACTIVE_SEAT_REQUIRED"
                      if self._host.command_phase() == "AUTHENTICATED"
                      else "UNIVERSAL_SIGN_IN_REQUIRED"),
            "canSend": False, "grantEnabled": False, "routeEligible": False,
        }

    def prepare(self, original: OriginalReply) -> PrivatePhoneSendPreparation | None:
        """Genuine current identity + exact original; output remains HOLD.

        The line is explicitly *candidate* data, never verified authority.
        Keep the original text and recipient only inside the Phone owner.
        """
        if not valid_original(original):
            return None
        identity = self._host.private_connections_identity()
        if identity is None:
            return None
        candidate = PrivatePhoneSendPreparation(
            identity=identity, operation_id=original.operation_id,
            profile_id=original.profile, candidate_line_id=original.line,
            original_sha256=original_commitment(original),
        )
        if not self._host.connections_identity_is_current(identity):
            return None
        return candidate

    def still_matches(self, prepared: PrivatePhoneSendPreparation,
                      original: OriginalReply) -> bool:
        """Only current private binding consistency, never send permission."""
        if type(prepared) is not PrivatePhoneSendPreparation or not valid_original(original):
            return False
        return (self._host.connections_identity_is_current(prepared.identity)
                and prepared.operation_id == original.operation_id
                and prepared.profile_id == original.profile
                and prepared.candidate_line_id == original.line
                and prepared.original_sha256 == original_commitment(original)
                and self._host.connections_identity_is_current(prepared.identity))
