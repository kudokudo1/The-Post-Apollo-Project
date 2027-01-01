"""Copied into pinned upstream tests by isolated CI. Real private D-Bus sender.

Synthetic server and registry with existing production MessagesService and
CallerGuard; no upstream daemon, phone state, provider Send or session access.
"""
from dataclasses import replace
import json
import threading
import dbus
import dbus.mainloop
import pytest
from blueferry.notification_reply_binding import NotificationReplyBindings
from blueferry.protocol import MESSAGES_IFACE, OBJECT_PATH
from test_dbus_integration import public_service, _dispatch_until, _request_in_thread

pytestmark = pytest.mark.private_dbus
PROFILE = "11111111-1111-4111-8111-111111111111"
NOTIFICATIONS = "org.freedesktop.Notifications"

def test_exact_actual_notification_server_sender(public_service):
    name, pending, _, _, service = public_service
    server = dbus.SessionBus(private=True, mainloop=dbus.mainloop.NULL_MAIN_LOOP)
    observer = dbus.SessionBus(private=True, mainloop=dbus.mainloop.NULL_MAIN_LOOP)
    assert int(server.request_name(NOTIFICATIONS, dbus.bus.NAME_FLAG_DO_NOT_QUEUE)) == 1
    session = object()
    registry = NotificationReplyBindings(server=lambda:str(observer.get_name_owner(NOTIFICATIONS)),
                                         route=lambda:(PROFILE,session))
    binding=registry.candidate("fixture-handle",60000)
    assert registry.register(42,binding)
    service.operations.dependencies=replace(service.operations.dependencies,
        resolve_notification_reply=lambda sender,nid,token,challenge:
            registry.resolve(sender=sender,nid=nid,token=token,challenge=challenge))
    def from_server(challenge):
        result={}
        def call():
            try:
                iface=dbus.Interface(server.get_object(name,OBJECT_PATH,introspect=False),MESSAGES_IFACE)
                result["value"]=json.loads(str(iface.ResolveNotificationReply(
                    dbus.UInt32(42),binding.token,challenge,timeout=5)))
            except Exception as error:
                result["error"]=error
        worker=threading.Thread(target=call)
        worker.start()
        _dispatch_until(lambda:bool(result));worker.join(1)
        assert "error" not in result,result
        return result["value"]
    try:
        outsider,result=_request_in_thread(name,"ResolveNotificationReply",dbus.UInt32(42),binding.token,"a"*64)
        _dispatch_until(lambda:bool(result));outsider.join(1)
        assert json.loads(str(result["value"]))=={}
        result=from_server("a"*64)
        assert result["incomingHandle"]=="fixture-handle" and result["profile"]==PROFILE
        assert from_server("a"*64)=={}
        registry.retire(42)
        assert from_server("b"*64)=={}
        assert pending.empty() # Existing provider Send/OBEX never called.
    finally:
        server.release_name(NOTIFICATIONS)
        server.close();observer.close()
