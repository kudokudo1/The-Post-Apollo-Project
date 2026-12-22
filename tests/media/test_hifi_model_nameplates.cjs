const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const source = fs.readFileSync(path.join(__dirname, "../../widgets/MediaDeckW.qml"), "utf8");
assert.match(source, /deckModelName: "PX-0"/);
assert.match(source, /receiverModelName: "PX-10"/);
assert.match(source, /widgetHeading: deck\.deckModelName \+ " \/\/ HI-FI"/);
assert.match(source, /objectName: "mediaDeckReceiverBayLabel"[\s\S]{0,150}text: deck\.receiverModelName/);
assert.match(source, /moduleName: deck\.receiverModelName \+ " Receiver"/);
assert.doesNotMatch(source, /text: deck\.receiverModelName \+ " DOCK"/);
// Model name changes must not rename persisted launcher/routing/source identifiers.
assert.match(source, /widgetName: "Media Deck"/);
assert.match(source, /contextTraySources: \["HI-FI", "HDMI"/);
assert.match(source, /receiverEmpressSocketId: "receiver:empress-in"/);
assert.match(source, /beginNativeDetach\("receiver"\)/);
console.log("PASS PX-0 and PX-10 nameplates, detached title and unchanged identity keys");
