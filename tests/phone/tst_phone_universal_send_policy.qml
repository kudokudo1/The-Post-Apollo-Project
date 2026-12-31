import QtQuick
import QtTest
import "../../services/connections/ConnectionsBrokerPolicy.js" as BrokerPolicy

TestCase {
    name: "UniversalPhoneSendPolicy"
    function test_closed_exact_phone_scope() {
        const requirement=BrokerPolicy.requirement("blueferry-phone");
        verify(requirement.known);
        compare(requirement.grantEnabled,false);
        compare(requirement.operations.length,1);
        compare(requirement.operations[0],"messages.send");
        compare(requirement.consumers.length,2);
        compare(requirement.consumers[0],"social-phone");
        compare(requirement.consumers[1],"notifications-phone");
        compare(requirement.credentialKind,"enrolled-iphone-default-messaging-route");
        const notificationDecision=BrokerPolicy.decision({provider:"blueferry-phone",consumer:"notifications-phone",operation:"messages.send",approved:true});
        compare(notificationDecision.allowed,false);
        compare(notificationDecision.reason,"TRUSTED_BROKER_NOT_ACTIVATED");
        compare(BrokerPolicy.decision({provider:"blueferry-phone",consumer:"notifications-phone",operation:"messages.read"}).reason,"SCOPE_NOT_ALLOWED");
        const decision=BrokerPolicy.decision({provider:"blueferry-phone",consumer:"social-phone",operation:"messages.send",approved:true});
        compare(decision.allowed,false);
        compare(decision.reason,"TRUSTED_BROKER_NOT_ACTIVATED");
        compare(BrokerPolicy.decision({provider:"blueferry-phone",consumer:"social-phone",operation:"messages.read"}).reason,"SCOPE_NOT_ALLOWED");
        compare(BrokerPolicy.decision({provider:"blueferry-phone",consumer:"notifications-mail",operation:"messages.send"}).reason,"CONSUMER_NOT_REGISTERED");
        compare(BrokerPolicy.decision({provider:"proton-mail",consumer:"social-mail",operation:"mail.send"}).allowed,false);
        compare(BrokerPolicy.decision({provider:"nasa-firms",consumer:"weather-earth",operation:"fires.hotspots.read"}).allowed,false);
    }
}
