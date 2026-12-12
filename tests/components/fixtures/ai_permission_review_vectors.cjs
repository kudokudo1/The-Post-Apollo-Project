// III.5c test-only bridge: execute the actual UI policy, not copied review logic.
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const root = path.resolve(__dirname, "../../..");
const source = fs.readFileSync(path.join(root, "services/connections/AiPermissionPreviewPolicy.js"), "utf8");
const policy = vm.createContext({});
vm.runInContext(source.replace(/^\.pragma library\s*/m, ""), policy);
const fields = Array.from(policy.fieldNames());
const durations = Array.from(policy.durations());
const vectors = [];
const savedIntents = [];
for (const seconds of durations) {
    for (let mask = 1; mask < 2 ** fields.length; mask++) {
        let draft = policy.selectNote(policy.blank());
        // Reverse toggle order proves the policy produces canonical field order.
        for (let i = fields.length - 1; i >= 0; i--) {
            if (mask & (1 << i)) draft = policy.toggleField(draft, fields[i]);
        }
        draft = policy.setDuration(draft, seconds);
        vectors.push({mask, seconds, review: policy.review(draft)});
        const saved = policy.savedReview(draft, {sourceHash:"a".repeat(64),
            notes:[{id:"n7",title:"LOCAL PRIVATE TITLE",revision:4}]},"n7");
        savedIntents.push({mask,seconds,intent:policy.releaseIntent(saved)});
    }
}
const empty = policy.review(policy.blank());
const noFields = policy.review(policy.selectNote(policy.blank()));
process.stdout.write(JSON.stringify({vectors, empty, noFields, savedIntents}));
