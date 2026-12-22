import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import vm from "node:vm";

const path = new URL("../../services/system/SystemDetailDemand.js", import.meta.url);
const ctx = vm.createContext({});
vm.runInContext(readFileSync(path, "utf8"), ctx);
const request = (category, subscribed = true) => ({entry:{category}, subscribed});
const kinds = (...requests) => Array.from(ctx.contributorKinds(requests));

assert.deepEqual(kinds(request("cpu"), request("MEMORY")), ["CPU","MEMORY"]);
assert.deepEqual(kinds(request("GPU", false), request("STORAGE")), ["STORAGE"]);
assert.deepEqual(kinds(request("GPU", false), request("GPU")), ["GPU"]);
assert.deepEqual(kinds(request("GPU"), request("GPU")), ["GPU"]);
assert.deepEqual(kinds(null, {}, request("NETWORK"), request("CPU", false)), []);
console.log("PASS exact detailed attribution union; paused CPU demand leaves other consumers intact");
