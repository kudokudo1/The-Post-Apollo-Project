const test=require('node:test'),assert=require('node:assert/strict');
const guard=require('../../components/MenuKeyboardFocusPolicy.js');
test('native editor and explicit control ownership block ancestor navigation',()=>{
    for(const item of [{inputMethodComposing:false},{cursorPosition:0,select(){}},{undo(){},redo(){}},
        {selectorProfile:"step"},{menuKeyboardInputOwned:true},{dragging:true},{parent:{menuKeyboardInputOwned:true}}])
        assert.equal(guard.protectedFocus(item),true);
    for(const item of [null,{},{parent:{}},{dragging:false},{label:"button"}])assert.equal(guard.protectedFocus(item),false);
});
test('AppControl query preserves native movement/selection, empty selector and explicit Enter',()=>{
    for(const key of [16777217,16777218,16777234,16777235,16777236,16777237]){
        assert(guard.searchNavigationReserved(key,0,true,true,false));
        assert(!guard.searchNavigationReserved(key,0,true,false,false));
    }
    assert(!guard.searchNavigationReserved(16777220,0,true,true,false));
    assert(guard.searchNavigationReserved(16777220,1,true,true,false));
    assert(guard.searchNavigationReserved(65,0,true,false,true));
    assert(!guard.searchNavigationReserved(16777234,1,false,true,false));
});
