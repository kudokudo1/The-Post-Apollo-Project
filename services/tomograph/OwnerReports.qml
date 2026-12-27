pragma Singleton
import QtQuick
import "KnowledgeAccountingView.js" as KnowledgeAccounting

// Passive, session-local scalar mailbox. No imports of monitored owners.
QtObject {
    id: reports
    property var _connections: null
    property var _sound: null
    property var _knowledge: null
    property var _knowledgeAccounting: null
    property var _brokerStatus: null
    readonly property var brokerStatus: _brokerStatus
    function publishBrokerStatus(value) {
        if (!["NOT CHECKED","CHECKING","SERVICE_ACQUIRED","SERVICE_NOT_RUNNING",
            "DBUS_PROBE_TOOL_MISSING","SESSION_BUS_UNAVAILABLE","UNEXPECTED_DBUS_RESPONSE","UNVERIFIED"].includes(value)
                || _brokerStatus === value) return;
        _brokerStatus = value;
    }
    function publishKnowledgeAccounting(value) {
        const copy=KnowledgeAccounting.normalize(value);
        if(copy) _knowledgeAccounting=copy;
    }
    function readKnowledgeAccounting() { return KnowledgeAccounting.normalize(_knowledgeAccounting); }
    readonly property var knowledgeOutcome: _knowledge
    function publishKnowledge(outcome) {
        if (!["RUNNING","DRAINING","READY","FAILED","INVALID_RESPONSE","CANCELLED","TIMED_OUT"].includes(outcome) || _knowledge === outcome) return;
        _knowledge = outcome;
    }
    readonly property var connectionsPublicSources: _connections === null ? null : _connections.publicSources
    readonly property var connectionsKeyRequired: _connections === null ? null : _connections.keyRequired
    readonly property var connectionsUnverifiedAccounts: _connections === null ? null : _connections.unverifiedAccounts
    readonly property var soundBusy: _sound === null ? null : _sound.busy
    readonly property var soundLoaded: _sound === null ? null : _sound.loaded
    function publishConnections(publicSources, keyRequired, unverifiedAccounts) {
        if (![publicSources,keyRequired,unverifiedAccounts].every(n => Number.isSafeInteger(n) && n>=0)) return;
        if (_connections !== null && connectionsPublicSources === publicSources && connectionsKeyRequired === keyRequired && connectionsUnverifiedAccounts === unverifiedAccounts) return;
        _connections = {publicSources:publicSources,keyRequired:keyRequired,unverifiedAccounts:unverifiedAccounts};
    }
    function publishSound(busy, loaded) {
        if (typeof busy !== "boolean" || typeof loaded !== "boolean") return;
        if (_sound !== null && soundBusy === busy && soundLoaded === loaded) return;
        _sound = {busy:busy,loaded:loaded};
    }
}
