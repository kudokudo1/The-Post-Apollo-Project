"""One protected PHONE read exchange over mutually authenticated TLS 1.3.

This module owns connected sockets exclusively, but creates no listener,
endpoint, certificate, enrollment or signer. Expected peer leaf fingerprints,
CA contexts and the server hostname must come from the future protected owner,
not from a caller/response field. TLS authenticates transport; it never grants
PHONE permission or establishes independently administered history custody.
"""
import hmac
import socket
import ssl
import struct
import time

from PhoneCustodianProtocol import HEX64, _hold, _ref, _sha
from PhoneCustodianHeadWire import MAX_PACKET, MAX_TIMEOUT, packet, unpack


class PinnedTlsChannel:
    """One duplex request/reply on a previously connected stream. Owns socket.

    Handshake plus all framed IO use one monotonic deadline. Either a successful
    or failed exchange retires the channel on closing; there is no fallback or
    reconnect. Only the signed wire owner interprets received packets.
    """
    def __init__(self, raw, context, *, peer_fingerprint, server_side,
                 server_hostname=None, timeout=MAX_TIMEOUT):
        self._sock=None
        if (type(raw) is not socket.socket or raw.family not in
                (socket.AF_INET,socket.AF_INET6,socket.AF_UNIX) or
                (raw.type&15)!=socket.SOCK_STREAM or
                type(context) is not ssl.SSLContext or
                context.verify_mode!=ssl.CERT_REQUIRED or
                context.minimum_version!=ssl.TLSVersion.TLSv1_3 or
                type(server_side) is not bool or
                not _ref(peer_fingerprint,HEX64) or
                type(timeout) not in (int,float) or not 0<timeout<=MAX_TIMEOUT or
                (server_side and (server_hostname is not None or context.check_hostname)) or
                (not server_side and (not context.check_hostname or
                 type(server_hostname) is not str or not server_hostname or len(server_hostname)>253))):
            _hold("TLS_EXACT_PROTECTED_CONTEXT_REQUIRED")
        self._server_side=server_side
        self._sent=False
        self._received=False
        self._deadline=time.monotonic()+timeout
        try:
            raw.getpeername()
            raw.settimeout(self._remaining())
            self._sock=context.wrap_socket(raw,server_side=server_side,
                server_hostname=server_hostname,do_handshake_on_connect=False)
            self._sock.settimeout(self._remaining())
            self._sock.do_handshake()
            presented=self._sock.getpeercert(binary_form=True)
            if self._sock.version()!="TLSv1.3" or not presented or not hmac.compare_digest(_sha(presented),peer_fingerprint):
                _hold("TLS_PEER_PIN_OR_VERSION_REFUSED")
            self._remaining()
        except (OSError,ValueError):
            self.close()
            raw.close()
            _hold("TLS_AUTHENTICATION_UNKNOWN_HOLD")
    def _remaining(self):
        remaining=self._deadline-time.monotonic()
        if remaining<=0:
            _hold("TLS_DEADLINE_UNKNOWN_HOLD")
        return remaining
    def close(self):
        sock,self._sock=self._sock,None
        if sock is not None:sock.close()
    def __enter__(self):
        return self
    def __exit__(self,*_):
        self.close()
    def _read_exact(self,size):
        data=bytearray()
        while len(data)<size:
            self._sock.settimeout(self._remaining())
            chunk=self._sock.recv(size-len(data))
            if not chunk:_hold("TLS_INCOMPLETE_ACK_UNKNOWN_HOLD")
            data.extend(chunk)
        self._remaining()
        return bytes(data)
    def receive(self):
        if self._sock is None or self._received or (not self._server_side and not self._sent):
            _hold("TLS_RECEIVE_ORDER_REFUSED")
        self._received=True
        try:
            size=struct.unpack("!I",self._read_exact(4))[0]
            if not 0<size<=MAX_PACKET:_hold("TLS_FRAME_SIZE_REFUSED")
            return unpack(self._read_exact(size))
        except (OSError,ValueError):
            self.close()
            _hold("TLS_RECEIPT_REFUSED_UNKNOWN_HOLD")
    def send(self,wire,signature):
        if self._sock is None or self._sent or (self._server_side and not self._received):
            _hold("TLS_SEND_ORDER_REFUSED")
        self._sent=True
        try:
            data=packet(wire,signature)
            if not 0<len(data)<=MAX_PACKET:_hold("TLS_FRAME_SIZE_REFUSED")
            self._sock.settimeout(self._remaining())
            self._sock.sendall(struct.pack("!I",len(data))+data)
            self._remaining()
        except (OSError,ValueError):
            self.close()
            _hold("TLS_SEND_UNKNOWN_HOLD")
