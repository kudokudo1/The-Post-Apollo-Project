.pragma library

// Output selection only: no Sway requests, filesystem writes, or mode changes.
function nameValid(name) {
    return typeof name === "string" && (name === "" || /^[A-Za-z0-9][A-Za-z0-9._-]{0,95}$/.test(name));
}

function fromText(contents) {
    try {
        const value = JSON.parse(contents);
        if (value && value.version === 1 && nameValid(value.output))
            return value.output;
    } catch (error) {}
    return null;
}

function resolve(outputs, name) {
    if (name !== "")
        return outputs.find(output => output.name === name && output.width > 0 && output.height > 0) ?? null;

    // (0,0) is the normal Sway desktop origin. An output at a different
    // position arriving first is not a reason to flash the dock there.
    return outputs.find(output => output.x === 0 && output.y === 0
                        && output.width > 0 && output.height > 0) ?? null;
}
