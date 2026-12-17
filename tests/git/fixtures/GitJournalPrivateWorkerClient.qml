import QtQuick
import Quickshell
import Quickshell.Io
import "services/git"

// Selected only by the disposable fixture. No process code or selector in
// production can construct this component.
GitJournalClientCore {
    writerKind: "WORKER"
    writerComponent: Component {
        Scope {
            id: transport
            readonly property string epoch: Quickshell.env("GITW_PRIVATE_FIXTURE_EPOCH")
            readonly property string token: Quickshell.env("GITW_PRIVATE_FIXTURE_TOKEN")
            property bool everConnected: false
            signal externalJournalReceipt(var receipt)
            signal journalTransportLost()
            function requestJournal(ticket, request) {
                if (!socket.connected || !epoch || !token)
                    return false;
                const text = JSON.stringify({epoch:epoch, token:token, ticket:ticket,
                    snapshot:request.snapshot, metadata:request.metadata,
                    detail:request.detail, succeeded:request.succeeded}) + "\n";
                if (text.length > 6 * 1024 * 1024)
                    return false;
                socket.write(text);
                socket.flush();
                return true;
            }

            Socket {
                id: socket
                connected: true
                path: Quickshell.env("GITW_PRIVATE_FIXTURE_SOCKET")
                onConnectedChanged: {
                    if (connected)
                        transport.everConnected = true;
                    else if (transport.everConnected)
                        transport.journalTransportLost();
                }
                parser: SplitParser {
                    onRead: text => {
                        if (text.length > 4096)
                            return;
                        try {
                            const message = JSON.parse(text);
                            if (message.epoch === transport.epoch && message.receipt) {
                                transport.externalJournalReceipt(message.receipt);
                                if (Quickshell.env("GITW_PRIVATE_FIXTURE_FAULT") === "handoff-loss"
                                        && message.receipt.phase === "BEFORE")
                                    transport.journalTransportLost();
                            }
                        } catch (_) {}
                    }
                }
            }
        }
    }
}
