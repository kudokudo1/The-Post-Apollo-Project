// Exact press/release semantics for the one physical cartridge connector.
// Each host alone decides which actual receipt is staged/recorded/retained.
function operation(button,buttons,allow) {
    if (button===buttons.feed && allow.feed) return "feed";
    if (button===buttons.eject && allow.eject) return "eject";
    if (button===buttons.cycle && allow.cycle) return "cycle";
    return "";
}
function press(receipt,button,x,y,buttons,allow) {
    const action=operation(button,buttons,allow);
    return receipt && action ? {receipt,action,button,x,y} : null;
}
function exceedsDrag(press,x,y) {
    return !!press && Math.hypot(x-press.x,y-press.y)>6;
}
function release(pressed,receipt,button,buttons,allow,moved) {
    if (!pressed || moved || pressed.receipt!==receipt || pressed.button!==button)
        return "";
    const now=operation(button,buttons,allow);
    return now===pressed.action ? now : "";
}
function profile(height,depth,inset,up) {
    const pivot=5, railHeight=9;
    return {
        bedY: up ? railHeight-pivot-height : pivot,
        openingTop: up ? railHeight-inset-depth : inset,
        insideChassis: up ? railHeight-pivot : pivot
    };
}
