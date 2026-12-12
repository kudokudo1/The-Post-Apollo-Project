from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SHARED = ROOT / "components" / "ConversationFeed.qml"
QMLDIR = ROOT / "components" / "qmldir"
WRAPPER = ROOT / "widgets" / "messanger" / "ChatFeed.qml"
ADAPTER = ROOT / "services" / "hospital" / "HospitalRoomConversationAdapter.qml"
ROOM_CHAT = ROOT / "widgets" / "HospitalRoomChatView.qml"
PROVIDERS = ROOT / "services" / "hospital" / "HospitalProviderService.qml"
DOCTORS = ROOT / "services" / "hospital" / "HospitalDoctorService.qml"
HOSPITAL = ROOT / "widgets" / "HospitalW.qml"

assert SHARED.is_file(), SHARED

qmldir = QMLDIR.read_text()
assert "ConversationFeed 1.0 ConversationFeed.qml" in qmldir

wrapper = WRAPPER.read_text()
assert "import qs.components" in wrapper
assert "ConversationFeed {" in wrapper
assert "SessionAdapter" not in wrapper
assert len(wrapper.splitlines()) < 20

shared = SHARED.read_text()
assert "session-cli" not in shared
assert "SessionAdapter" not in shared
assert "HospitalRoom" not in shared
assert "HospitalSession" not in shared

assert "property int messageTextFormat: Text.PlainText" in shared
assert 'property string emptyConversationLabel: "SELECT A CONTACT"' in shared
assert 'property string composerPlaceholder: "MESSAGE..."' in shared
assert 'property string sendLabel: "SEND"' in shared
assert 'property string sendingLabel: "SENDING"' in shared
assert "textFormat: chatFeed.messageTextFormat" in shared

print("conversation surface contracts: PASS")


assert ADAPTER.is_file(), ADAPTER
adapter = ADAPTER.read_text()
for field in (
    "property var conversations:",
    "property string selectedConversationId:",
    "property var messages:",
    "property bool messagesLoading:",
    "property bool sending:",
    "property int sendSuccessSerial:",
):
    assert field in adapter, field

assert "function loadMessages(conversationId)" in adapter
assert "function refreshMessages()" in adapter
assert "function sendMessage(conversationId, textValue)" in adapter
assert '"hospital",\n            "rooms"' in adapter
assert '"hospital",\n            "messages"' in adapter
assert '"agent",\n            "session-create"' in adapter
assert '"agent",\n            "turn"' in adapter
assert '"--prompt-json-stdin"' in adapter
assert "stdinEnabled: true" in adapter
assert "turnProcess.write(" in adapter
assert "function compatibleSession(rows)" in adapter
assert '"hospital",\n            "sessions"' in adapter
assert "function discoverSession(roomIdValue, continueAfter)" in adapter
assert "function createSessionForPendingTurn()" in adapter
assert "function runPendingTurn()" in adapter
assert "Quickshell.execDetached" not in adapter
assert '"kitty"' not in adapter
assert "codex" not in adapter.lower()
assert "hermes" not in adapter.lower()

print("hospital live doctor adapter contract: PASS")


assert ROOM_CHAT.is_file(), ROOM_CHAT
room_chat = ROOM_CHAT.read_text()
assert "ConversationFeed {" in room_chat
assert "HospitalRoomConversationAdapter {" in room_chat
assert "messageTextFormat: Text.MarkdownText" in room_chat
assert 'emptyConversationLabel: "SELECT A ROOM"' in room_chat
assert "adapter.sendMessage(conversationId, text)" in room_chat

print("hospital room chat view contract: PASS")


adapter = ADAPTER.read_text()
assert "function bindRoom(roomValue)" in adapter
assert '"room-bind"' in adapter
assert "property bool bindingRoom:" in adapter
assert "property var queuedRoomBinding:" in adapter
assert "signal roomBound(var room)" in adapter

room_chat = ROOM_CHAT.read_text()
for field in (
    'property string repository: ""',
    'property string patientId: ""',
    'property string team: ""',
    'property string branch: ""',
    'property string bedPath: ""',
    'property string assignmentId: ""',
):
    assert field in room_chat, field
assert "function roomBinding()" in room_chat
assert "adapter.bindRoom(root.roomBinding())" in room_chat

print("hospital room binding contract: PASS")


room_chat = ROOM_CHAT.read_text()
assert 'property string providerId: ""' in room_chat
assert 'property string doctorId: ""' in room_chat
assert "readonly property string activeSessionId: adapter.activeSessionId" in room_chat
assert "providerId: root.effectiveProviderId" in room_chat
assert "doctorId: root.doctorId" in room_chat
assert "workingDirectory: root.bedPath" in room_chat
assert 'return root.effectiveProviderId ? "READY TO CONNECT" : "ROOM CHAT";' in room_chat

print("hospital live doctor chat view contract: PASS")


assert PROVIDERS.is_file(), PROVIDERS
providers = PROVIDERS.read_text()
assert '"agent",\n            "providers"' in providers
assert "property var providers:" in providers
assert "function providerById(value)" in providers
assert "readonly property int readyCount:" in providers
assert "codex" not in providers.lower()
assert "hermes" not in providers.lower()
assert "Quickshell.execDetached" not in providers

assert DOCTORS.is_file(), DOCTORS
doctors = DOCTORS.read_text()
# Native H1 read-only Doctor directory replaces the legacy desktop PX
# command. Missing protected native access must fail closed; no write fallback.
assert '"/usr/libexec/post-apollo/hospital/hospital-room-read"' in doctors
assert 'process.exec([nativeReaderPath, "doctor-directory"]);' in doctors
assert 'readonly property bool protectedDoctorWritesReady: false' in doctors
assert 'HOSPITAL DOCTOR WRITE // PROTECTED ROUTE NOT ENABLED' in doctors
assert '"doctor-put"' not in doctors
assert "function doctorById(value)" in doctors
assert "function saveDoctor(idValue, nameValue, roleValue, statusValue)" in doctors
assert "function releaseDoctor(idValue)" in doctors
assert "provider" not in doctors.lower()

print("hospital staffing services contracts: PASS")


assert HOSPITAL.is_file(), HOSPITAL
hospital = HOSPITAL.read_text()
for needle in (
    'property string selectedDoctorId: ""',
    'property string selectedProviderId: ""',
    'function openRoomChat()',
    'function openRoomDoctor()',
    'HospitalDoctorService {',
    'HospitalProviderService {',
    'id: roomAiDock',
    'model: ["QUICK", "CHAT", "DOCTOR"]',
    'HospitalRoomChatView {',
    'visible: root.operationsSurface === "chat"',
    'visible: root.operationsSurface === "doctor"',
    'doctorId: root.selectedDoctorId',
    'providerId: root.selectedProviderId',
):
    assert needle in hospital, needle

assert 'modelData !== "QUICK"' in hospital
assert 'root.openRoomChat();' in hospital
assert 'root.openRoomDoctor();' in hospital
assert "Quickshell.execDetached" not in hospital[hospital.find("id: roomAiDock"):hospital.find("id: roomInspectActions")]

# Room recovery reads PX rooms rather than assuming Git audit supplies providerId.
# Only an explicit user-selected provider may be written to PX room-bind.
assert 'property string explicitRoomProviderId: ""' in hospital
assert 'property string explicitRoomProviderTeam: ""' in hospital
assert 'roomChatView.storedProviderId' in hospital
assert 'onStoredProviderIdChanged: root.syncRoomAISelection()' in hospital
assert 'root.explicitRoomProviderTeam = "";' in hospital
assert 'root.explicitRoomProviderId = "";' in hospital
assert 'root.selectedProviderId = "";' in hospital
assert 'root.explicitRoomProviderTeam = root.selectedRoomTeam;' in hospital
assert 'root.explicitRoomProviderId = provider;' in hospital
assert 'root.explicitRoomProviderTeam === root.selectedRoomTeam' in hospital
assert 'explicitProviderIdToPersist:' in hospital

assert 'readonly property string storedProviderId:' in room_chat
assert 'readonly property string effectiveProviderId:' in room_chat
assert 'property string explicitProviderIdToPersist: ""' in room_chat
assert 'onExplicitProviderIdToPersistChanged: scheduleRoomBinding()' in room_chat
assert 'providerId: root.effectiveProviderId' in room_chat
binding = room_chat.split("function roomBinding()", 1)[1].split(
    "function syncRoomBinding()", 1
)[0]
assert 'const explicitProvider =' in binding
assert 'if (explicitProvider)' in binding
assert 'binding.providerId = explicitProvider;' in binding
assert 'return binding;' in binding
assert 'root.providerId' not in binding

assert 'const roomProviderId = String(room.providerId || "").trim();' in adapter
assert 'if (roomProviderId) {' in adapter
assert 'args.push("--provider-id");' in adapter
assert 'args.push(roomProviderId);' in adapter

print("hospital Room provider recovery and explicit-write contracts: PASS")
print("hospital room AI dock contracts: PASS")


# Existing Room/Provider adapter still enforces desktop PX compatibility;
# Doctor directory has deliberately cut over to the protected native reader.
for service_path in (ADAPTER, PROVIDERS):
    service = service_path.read_text()
    assert '.local/share/post-apollo-dev-runtime/bin/px' in service, service_path
    assert '.local/bin/px' in service, service_path
    assert 'function compactPxError(value, context)' in service, service_path
    assert 'PX RUNTIME OUT OF DATE // UPDATE POST-APOLLO DEV EXPERIENCE' in service, service_path
assert 'process.exec([nativeReaderPath, "doctor-directory"]);' in doctors
assert '.local/share/post-apollo-dev-runtime/bin/px' not in doctors
assert '.local/bin/px' not in doctors

shared = SHARED.read_text()
assert "maximumLineCount: 5" in shared
assert "maximumLineCount: 3" in shared
assert "elide: Text.ElideRight" in shared

hospital = HOSPITAL.read_text()
doctor_view = hospital[hospital.find("id: roomDoctorView"):]
assert "maximumLineCount: 4" in doctor_view
assert "clip: true" in doctor_view

print("hospital PX compatibility and error containment: PASS")


"""DW6p/DW7b source contracts; native external geometry still requires acceptance."""
from pathlib import Path

root = Path(__file__).resolve().parents[2]
s = (root / "widgets/messanger/MessagingW.qml").read_text()
assert "managedChrome.visible: nativeChromeActive || messagingWindow.externalHeaderVisible" in s
assert "&& !messagingWindow.externalSelected" in s
assert "&& !appSelector.settingsOpen && !appSelector.phoneOpen" in s
assert "&& (appSelector.publisherOpen || messagingWindow.nativeChatSelected" in s
assert "|| (messagingWindow.providerAccessSelected && !messagingWindow.providerWebOpen))" in s
assert "nativeHeaderHeight: (nativeChromeActive || messagingWindow.externalHeaderVisible) ? 56 : 0" in s
assert "onManagedCloseRequested: if (nativeChromeActive || messagingWindow.externalHeaderVisible) messagingWindow.requestSocialClose()" in s
assert 'readonly property bool externalHeaderVisible: headerContextReady && headerOwner.layout.state === "V2"' in s
assert 'property bool externalHeaderEnabled: Quickshell.env("POST_APOLLO_SOCIAL_HEADER") !== "0"' in s
begin = s.split("function maybeStartExternalHeader(payload)",1)[1].split("SocialExternalHeaderOwner {",1)[0]
assert "if (!externalHeaderEnabled)" in begin
assert "if (headerAttempted || headerBusy) return;" in begin
assert "if (!headerContextReady)" in begin
assert 'payload.ownedLegacyState !== "OWNED"' in begin
assert 'HeaderPolicy.layout(s).state!=="V1"' in begin
assert "HeaderPolicy.project(s.host,s.rail,s.inset,56)" in begin
assert "headerOwner.begin(s)" in begin
close = s.split("function requestSocialClose()",1)[1].split("function maybeStartExternalHeader",1)[0]
assert "if (afterHeader(function() { messagingWindow.menuOpen = false; })) return;" in close
assert "headerOwner.leave();" in s
assert "width: messagingWindow.externalHeaderVisible ? socialWindow.width : 0" in s
assert "height: messagingWindow.externalHeaderVisible ? 56 : 0" in s
assert s.count("y: messagingContent.nativeHeaderHeight") == 5
assert "topMargin: messagingContent.nativeHeaderHeight" in s
assert "discordY: sharedPanelY + discordInset" in s
assert "discordHeight: Math.max(1, sharedPanelHeight - (discordInset * 2))" in s
assert "y: phonePane.stageHoleY" in s
assert "height: messagingWindow.menuOpen ? socialWindow.height : 0" in s
assert "sizeOptions: [{ id: \"sway\", label: \"SWAY MANAGED\" }]" in s
assert "messagingContent.dismissMenus()" in s
phone = s.split("id: phonePane", 1)[1].split("height: messagingContent.height", 1)[0]
assert "y: 0" in phone and "nativeHeaderHeight" not in phone
for name in ("publisherPane", "providerAccessPanel"):
    block = s.split("id: " + name, 1)[1].split("visible:", 1)[0]
    assert "y: messagingContent.nativeHeaderHeight" in block, name
    assert "height: Math.max(0, messagingContent.height - y)" in block, name
assert "onNativeChromeActiveChanged: if (!nativeChromeActive)" in s
assert "managedChrome.active:" not in s
assert s.index("&& messagingContent.dismissMenus()") < s.index("if (appSelector.publisherOpen) {", s.index("Keys.onPressed: function (event)", s.index("id: keyboardFocus")))
print("DW6p/DW7b native Messaging managed header source contract PASS")
