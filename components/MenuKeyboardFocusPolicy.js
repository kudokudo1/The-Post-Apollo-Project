// Shared focus guard. Inspect only the active focus item and its ancestors.
// Never read text contents, change focus, accept events or bind global keys.
function protectedFocus(item) {
    let node=item, depth=0;
    while(node && depth++<64) {
        // Explicit owner opt-in also covers composite controls that do not
        // expose native TextInput/TextEdit properties themselves.
        if(node.menuKeyboardInputOwned===true
            || node.inputMethodComposing!==undefined
            || (typeof node.cursorPosition==="number" && typeof node.select==="function")
            || (typeof node.undo==="function" && typeof node.redo==="function")
            || node.selectorProfile!==undefined
            || node.dragging===true || node.activeDrag===true)
            return true;
        node=node.parent;
    }
    return false;
}
// AppControl's always-focused empty search doubles as the result selector.
// The first query character or active IME gives native editing precedence;
// unmodified Enter still performs the deliberate search-result action.
function searchNavigationReserved(key, modifiers, active, hasQuery, composing) {
    if(!active || (!hasQuery&&!composing))return false;
    return key===16777217 || key===16777218 || // Tab / Backtab
        (key>=16777234&&key<=16777237) || // arrows
        ((key===16777220||key===16777221)&&modifiers!==0) || // modified Return/Enter
        composing;
}
if(typeof module!=="undefined")module.exports={protectedFocus,searchNavigationReserved};
