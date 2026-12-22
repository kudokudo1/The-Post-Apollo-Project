.pragma library

var beats = ["A","B","Tesseract","Prism","A","B","Tesseract","Prism","Tesseract","A","Soul","Prism"];
var first = 1350;
var step = 700;
var windowMs = 165;
function when(index) { return first + step * index; }
function start() { return {index:0, score:0, notice:"Click as the cue reaches the line"}; }
function advance(state, elapsed) {
    let next=state.index;
    while (next<beats.length && elapsed>when(next)+windowMs) ++next;
    return next===state.index ? state : {index:next,score:state.score,notice:"Miss"};
}
function click(state, key, elapsed) {
    state=advance(state,elapsed);
    if (state.index>=beats.length) return state;
    if (Math.abs(elapsed-when(state.index))>windowMs)
        return {index:state.index,score:state.score,notice:"Wait for the line"};
    const hit=key===beats[state.index];
    return {index:state.index+1,score:state.score+(hit?1:0),notice:hit?"On beat":"Wrong cap"};
}
