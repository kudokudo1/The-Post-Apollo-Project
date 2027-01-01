"""Actual Connections consumer preparation from the existing Identity owner.

Host-only, no CLI, send IO, signer, OAuth or grant store. Carries
the actual active signed-identity lifetime binding and exact PHONE original
commitment to the future protected Connections issuer. No caller-supplied
principal, session, root, grant, route attestation or transport becomes trusted.
Personal iPhone scope is the enrolled handset default messaging route;
it never verifies or selects a carrier line or account.
C2a remains closed and no C3e/C5 production PHONE issuer is connected.
"""
from dataclasses import dataclass, field, replace

from desktop_host_lifecycle_v0 import DesktopHostLifecycle
from desktop_session_host_v0 import PrivateConnectionIdentity
from BlueFerryHostReplyPort import (OriginalReply, original_commitment, valid_original, resolve_notification_original)
from PhoneNotificationBinding import PrivateNotificationBinding, same_live_binding
from PhoneDefaultRouteObservation import (DEFAULT_ROUTE, PrivateDefaultRouteCandidate,
                                          observe_default_route)

PROVIDER = "blueferry-phone"
CONSUMER = "social-phone"
NOTIFICATION_CONSUMER = "notifications-phone"
OPERATION = "messages.send"


@dataclass(frozen=True, slots=True, repr=False)
class PrivatePhoneSendPreparation:
    """Private handoff only. Not signed or provider proof; never IPC or UI."""
    identity: PrivateConnectionIdentity = field(repr=False)
    operation_id: str
    profile_id: str
    route_scope: str
    candidate_route: PrivateDefaultRouteCandidate = field(repr=False)
    original_sha256: str
    consumer: str = CONSUMER
    notification_binding: PrivateNotificationBinding | None = field(default=None, repr=False)


class PhoneSendConnectionPreparation:
    """Bind an original to existing sign-in, without inventing consent.

    Construction with actual host object, not a UI display snapshot, matters.
    This is no process boundary: the separately authenticated installed owner
    must hold this object and obtain the exact provider/handset binding, C3e/C5
    one-use consent, revocation serialisation and durable reservation.
    """

    def __init__(self, identity_host: DesktopHostLifecycle, *, observe_route=observe_default_route):
        if type(identity_host) is not DesktopHostLifecycle:
            raise ValueError("existing Identity host required")
        self._host = identity_host
        self._observe_route = observe_route

    def status(self):
        return {
            "provider": PROVIDER, "consumer": CONSUMER, "operation": OPERATION,
            "state": ("ENROLLED_DEFAULT_ROUTE_AND_SEND_CONSENT_REQUIRED"
                      if self._host.private_connections_identity() is not None
                      else "CANONICAL_PRINCIPAL_OR_ACTIVE_SEAT_REQUIRED"
                      if self._host.command_phase() == "AUTHENTICATED"
                      else "UNIVERSAL_SIGN_IN_REQUIRED"),
            "canSend": False, "grantEnabled": False, "routeEligible": False,
        }

    def prepare(self, original: OriginalReply) -> PrivatePhoneSendPreparation | None:
        """Genuine current identity + exact original; output remains HOLD.

        The old original.line slot holds the fixed default-route scope only,
        not a line identifier. A route observation is not verified authority.
        Keep the original text and recipient only inside the Phone owner.
        """
        if not valid_original(original) or original.line != DEFAULT_ROUTE:
            return None
        identity = self._host.private_connections_identity()
        if identity is None:
            return None
        route = self._observe_route(original.profile)
        if type(route) is not PrivateDefaultRouteCandidate or route.profile != original.profile:
            return None
        candidate = PrivatePhoneSendPreparation(
            identity=identity, operation_id=original.operation_id,
            profile_id=original.profile, route_scope=DEFAULT_ROUTE, candidate_route=route,
            original_sha256=original_commitment(original),
        )
        if not self._host.connections_identity_is_current(identity):
            return None
        return candidate

    def prepare_notification(self, binding: PrivateNotificationBinding, *, rows, operation_id, body):
        """Construct a private exact Notification candidate, NOT a grant.

        The independent owner still must authenticate the provider and
        notification server, validate the challenge and obtain scoped consent.
        The caller retains the original only inside its protected owner.
        """
        if type(binding) is not PrivateNotificationBinding:
            return None
        candidate = resolve_notification_original(rows=rows, profile=binding.profile,
            incoming_handle=binding.incoming_handle, operation_id=operation_id, body=body)
        if candidate is None:
            return None
        prepared = self.prepare(candidate.original)
        if prepared is None or prepared.candidate_route.provider_owner != binding.provider_owner:
            return None
        return replace(prepared, consumer=NOTIFICATION_CONSUMER,
                       notification_binding=binding), candidate.original

    def still_matches_notification(self, prepared, original, *, binding, rows):
        """Re-resolve the exact original from a fresh live-card binding."""
        if (type(prepared) is not PrivatePhoneSendPreparation
                or prepared.consumer != NOTIFICATION_CONSUMER
                or not same_live_binding(prepared.notification_binding, binding)
                or not valid_original(original)):
            return False
        candidate = resolve_notification_original(rows=rows, profile=binding.profile,
            incoming_handle=binding.incoming_handle, operation_id=original.operation_id,
            body=original.body)
        return (candidate is not None and candidate.original == original
                and self._still_matches_original(prepared, original)
                and prepared.candidate_route.provider_owner == binding.provider_owner)

    def still_matches(self, prepared: PrivatePhoneSendPreparation,
                      original: OriginalReply) -> bool:
        # Social consent and notification consent must never be interchangeable.
        return (type(prepared) is PrivatePhoneSendPreparation
                and prepared.consumer == CONSUMER and prepared.notification_binding is None
                and self._still_matches_original(prepared, original))

    def _still_matches_original(self, prepared: PrivatePhoneSendPreparation,
                      original: OriginalReply) -> bool:
        """Only current private binding consistency, never send permission."""
        if (type(prepared) is not PrivatePhoneSendPreparation or not valid_original(original)
                or original.line != DEFAULT_ROUTE):
            return False
        return (self._host.connections_identity_is_current(prepared.identity)
                and prepared.operation_id == original.operation_id
                and prepared.profile_id == original.profile
                and prepared.route_scope == DEFAULT_ROUTE
                and self._observe_route(original.profile) == prepared.candidate_route
                and prepared.original_sha256 == original_commitment(original)
                and self._host.connections_identity_is_current(prepared.identity))
