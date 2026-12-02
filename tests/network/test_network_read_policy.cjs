const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const assert = require("node:assert/strict");
const test = require("node:test");
const root = path.join(__dirname, "../..");
const qml = fs.readFileSync(path.join(root, "modules/Network.qml"), "utf8");
const js = fs.readFileSync(path.join(root, "modules/NetworkReadPolicy.js"), "utf8");
const policy = vm.createContext({});
vm.runInContext(js.replace(/^\.pragma library\s*/m, ""), policy);
test("native signal is converted from a fraction, without false precision", () => {
    assert.equal(policy.signalPercent(0.756), 76);
    assert.equal(policy.signalPercent(0), 0);
    assert.equal(policy.signalPercent(1), 100);
    assert.equal(policy.signalPercent(null), 0);
    assert.equal(policy.signalPercent(NaN), 0);
});
test("Wi-Fi measurement remains receive link bitrate, not transmit or throughput", () => {
    assert.equal(policy.wifiRxMbps("tx bitrate: 866.7 MBit/s\nrx bitrate: 433.3 MBit/s"), "433");
    assert.equal(policy.wifiRxMbps("tx bitrate: 866.7 MBit/s"), "0");
    assert.equal(policy.wifiRxMbps("Not connected."), "0");
    assert.equal(policy.wifiRxMbps("rx bitrate: 1.2.3 MBit/s"), "0");
});
test("Ethernet speeds and interface names are validated", () => {
    assert.equal(policy.ethernetMbps("Speed: 2500Mb/s"), "2500");
    assert.equal(policy.ethernetMbps("Speed: 2.5Gb/s"), "2500");
    assert.equal(policy.ethernetMbps("Speed: Unknown!"), "0");
    for (const name of ["wlp2s0", "enp3s0", "enp3s0.20"]) assert.equal(policy.validInterface(name), true);
    for (const name of ["", "-x", "eth0;id", "a b", "abcdefghijklmnop"]) assert.equal(policy.validInterface(name), false);
    assert.equal(policy.ethernetStatus("wlp2s0:wifi:connected:Home\nenp3s0:ethernet:connected:Wired").name, "enp3s0");
    assert.equal(policy.ethernetStatus("enp3s0:ethernet:disconnected:").connected, false);
});
test("acquisition budget and existing consumers", () => {
    assert.ok(qml.includes("Networking.wifiEnabled === true"));
    assert.ok(qml.includes("root.active.signalStrength"));
    assert.ok(qml.includes("interval: 2000"));
    assert.ok(!qml.includes("interval: 500"));
    assert.ok(!qml.includes('"bash"'));
    assert.ok(!qml.includes("wifiEnabledProcess"));
    assert.ok(!qml.includes("wifiSignalProcess"));
    assert.equal((qml.match(/\.request\(\[/g) || []).length, 3);
    for (const token of ["if (pending || running)", "!exitSeen || !outputSeen",
        "epoch !== root.wifiEpoch", "epoch !== root.ethernetEpoch",
        "networkLinkProducer.observeDeviceResult(payload)",
        "networkInternetHealthProducer.observeDeviceResult(payload)",
        'Quickshell.execDetached(["nm-connection-editor"])',
        "POST_APOLLO_NETWORK_POLL_PAUSED", "observedWifiLinkMbps"])
        assert.ok(qml.includes(token), token);
});
