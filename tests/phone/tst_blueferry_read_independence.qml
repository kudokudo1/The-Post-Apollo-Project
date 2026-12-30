import QtQuick
import QtTest
import "../../services/messaging/adapters"

TestCase {
    id: fixture
    name: "BlueFerryReadIndependence"
    readonly property string profile: "123e4567-e89b-42d3-a456-426614174000"
    readonly property string context: "fictional-context-001"
    readonly property string thread: profile + ":fictional-thread"
    property bool selected: false
    property bool readReady: false

    BlueFerryAdapter {
        id: readAdapter
        active: true
    }
    BlueFerryReplyView {
        id: reply
        contextKey: readAdapter._contextKey
        conversationId: readAdapter.selectedConversationId
        readVisible: fixture.readReady && fixture.selected
    }
    function test_read_is_independent_of_send() {
        compare(reply.status, "");
        compare(reply.canSend, false);
        verify(readAdapter.beginHostView(context, profile, 1));
        const payload = {
            schema: "post-apollo.phone.blueferry-social-projection.v0",
            execution: "OFFLINE_PROJECTION_ONLY",
            serviceId: "blueferry", deviceProfileId: profile,
            authorization: "NOT_EVALUATED", routeEligible: false,
            conversations: [{
                id: thread, serviceId: "blueferry", type: "direct",
                displayNameInProfile: "Fictional", lastMessage: "Fixture message", unreadCount: 0
            }],
            messageSets: [{
                conversationId: thread, messages: [{
                    id: thread + ":message:fixture", conversationId: thread,
                    body: "Fixture message", direction: "incoming",
                    sent_at: "2026-01-01T00:00:00Z", timestampUnit: "iso8601-offset",
                    read: true
                }]
            }]
        };
        verify(readAdapter.applyHostProjection(context, 1, 1, "messages.read", payload));
        fixture.readReady = true;
        compare(readAdapter.conversations.length, 1);
        compare(reply.status, "");
        verify(readAdapter.loadMessages(thread));
        fixture.selected = true;
        compare(readAdapter.messages.length, 1);
        compare(readAdapter.messages[0].body, "Fixture message");
        compare(reply.status, "READ ONLY // SEND ACCESS NOT GRANTED");
        compare(reply.canSend,false);
        verify(!reply.requestReply(thread, "Fictional reply"));
        // Returning from DEVICE or a refresh/clear must not show send lock.
        fixture.readReady = false;
        compare(reply.status,"");
        verify(readAdapter.applyHostProjection(context, 1, 2, "messages.read", payload));
        fixture.readReady = true;
        compare(readAdapter.messages.length, 1);
        fixture.selected = false;
        compare(reply.status,"");
        readAdapter.forgetHostView();
        compare(readAdapter.messages.length,0);
        compare(reply.status,"");
    }
}
