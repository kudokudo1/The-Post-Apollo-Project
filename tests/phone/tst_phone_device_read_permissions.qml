import QtQuick
import QtTest
import "../../widgets/messanger"
import "../../widgets/messanger/PhoneReadPermissionView.js" as Permission

Item {
    id: fixture
    width: 370
    height: 300
    property var choices: []
    PhoneReadPermissions {
        id: pane
        width: 340
        mode: "UNKNOWN"
        onToggleRequested: function(capability) {
            fixture.choices.push(Permission.toggle(mode, capability));
        }
    }
    TestCase {
    name: "PhoneDeviceReadPermissions"
    when: windowShown
    function approved(m,c) {
        return {schema:"post-apollo.phone.personal-remembered-read.v0",
            execution:"LOCAL_USER_PREFERENCE_NOT_AUTHORITY",ownerKind:"PERSONAL",
            organizationAccess:false,sendingEnabled:false,state:"APPROVED",
            messagesAllowed:m,contactsAllowed:c};
    }
    function test_actual_buttons_and_exact_owner_actions() {
        const m=findChild(pane,"phoneReadPermissionMESSAGES");
        const c=findChild(pane,"phoneReadPermissionCONTACTS");
        verify(m);verify(c);
        compare(pane.mode,"UNKNOWN");
        verify(pane.sendRequirement.known);
        compare(pane.sendRequirement.operations[0],"messages.send");
        compare(pane.sendDecision.allowed,false);
        compare(pane.sendDecision.reason,"TRUSTED_BROKER_NOT_ACTIVATED");
        compare(pane.notificationSendDecision.allowed,false);
        compare(pane.notificationSendDecision.reason,"TRUSTED_BROKER_NOT_ACTIVATED");
        verify(findChild(pane,"phoneNotificationSendReadiness").text.includes("OPEN CONVERSATION"));
        verify(!m.interactive);verify(!c.interactive);
        mouseClick(m,20,16);compare(choices.length,0);
        const off=approved(false,false); off.state="APPROVAL_REQUIRED";
        pane.mode=Permission.fromReply(off);
        compare(pane.mode,"NONE");
        tryCompare(m,"interactive",true);
        wait(20);
        mouseClick(m,20,16);compare(choices.pop(),"m");
        pane.mode=Permission.fromReply(approved(true,false));
        compare(pane.mode,"MESSAGES");verify(m.granted);verify(!c.granted);
        mouseClick(c,20,16);compare(choices.pop(),"b");
        pane.mode=Permission.fromReply(approved(true,true));
        compare(pane.mode,"BOTH");
        mouseClick(m,20,16);compare(choices.pop(),"c");
        pane.mode=Permission.fromReply(approved(false,true));
        mouseClick(c,20,16);compare(choices.pop(),"revoke");
        pane.busy=true;mouseClick(c,20,16);compare(choices.length,0);
        pane.busy=false;pane.stageBlocked=true;mouseClick(m,20,16);compare(choices.length,0);
        pane.stageBlocked=false;
        const forged=approved(true,true); forged.sendingEnabled=true;
        compare(Permission.fromReply(forged),"UNKNOWN");
        compare(Permission.fromReply(approved(false,false)),"UNKNOWN");
        compare(Permission.toggle("BOTH","SEND"),"");
        const receipt=approved(true,true);
        compare(Permission.ticket(receipt),null);
        receipt.profileId="123e4567-e89b-42d3-a456-426614174000";
        receipt.contextKey="fixture-context-001";
        receipt.epoch=4;
        compare(Permission.ticket(receipt).epoch,4);
        compare(Permission.ticket(receipt).mode,"BOTH");
        receipt.contextKey="none";
        compare(Permission.ticket(receipt),null);
    }
}
}
