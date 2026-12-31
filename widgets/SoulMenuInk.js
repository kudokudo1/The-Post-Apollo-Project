.pragma library

// Visible UI notation only; no alteration to raw label, data, Accessible name,
// or user-authored values. The sampled mask is a separate hidden glyph.
function escape(s){return String(s).replace(/&/g,"&amp;").replace(/</g,"&lt;").replace(/>/g,"&gt;");}
function equal(a,b){return String(a).toLowerCase()===String(b).toLowerCase();}
function halo(ink,context,palette){
    if(equal(ink,palette.white)||equal(ink,"#ffffff"))return context||palette.cyan;
    if(equal(ink,palette.yellow))return palette.orange;
    if(equal(ink,palette.green))return palette.omnitrix;
    return ink;
}
function layout(raw,display,base,context,palette,modelInk,literalValues,literalText,unitsStandalone,colorWordInk,shortcutOperator=false){
    raw=String(raw??"");display=String(display??raw);const values=literalValues??[];const protectedRanges=[];
    for(const value of values){const s=String(value??"");if(!s)continue;let at=0;while((at=raw.indexOf(s,at))>=0){protectedRanges.push([at,at+s.length]);at+=s.length;}}
    const protectedAt=i=>literalText===true||protectedRanges.some(r=>i>=r[0]&&i<r[1]);
    const contextInk=context||halo(base,null,palette);const pieces=[];
    function add(value,face,glow){if(!value)return;const last=pieces[pieces.length-1];if(last&&last.face===face&&last.glow===glow)last.value+=value;else pieces.push({value,face,glow});}
    const generated=display!==raw&&display.endsWith("…");
    const modelColors={RGB:[palette.red,palette.green,palette.blue],CMYK:[palette.cyan,palette.magenta,palette.yellow,palette.white]};
    if(colorWordInk){modelColors.COLOR=[palette.red,palette.yellow,palette.green,palette.cyan,palette.magenta];modelColors.COLORS=modelColors.COLOR.concat([base]);}
    const units=new Set(["px","cm","mm","in","pt","dpi","ppi","kib","mib","gib","ms","s"]);
    for(let i=0;i<display.length;){
        if(generated&&i===display.length-1){add("…",palette.white,contextInk);i++;continue;}
        if(protectedAt(i)){add(display[i],base,contextInk);i++;continue;}
        // On an actual Zoom chord, only the terminal operator is a key.
        // Preceding "+" punctuation still joins modifiers in white.
        if(shortcutOperator&&i===display.length-1&&i===raw.length-1&&["+","-","−"].includes(display[i])){
            add(display[i]==="-"?"−":display[i],palette.orange,palette.orange);i++;continue;
        }
        const word=/^[A-Za-z]+/.exec(display.slice(i));
        if(word){const token=word[0],end=i+token.length,previous=display.slice(0,i),leading=i===0||!/[A-Za-z]/.test(display[i-1]);
            if((modelInk||colorWordInk&&["COLOR","COLORS"].includes(token.toUpperCase()))&&leading&&modelColors[token.toUpperCase()]&&![...token].some((_,n)=>protectedAt(i+n))){const colors=modelColors[token.toUpperCase()];for(let n=0;n<token.length;n++)add(token[n],colors[n],colors[n]);i=end;continue;}
            if(units.has(token.toLowerCase())&&leading&&(unitsStandalone&&i===0&&end===display.length||/\d(?:[kKmMgG])?\s*(?:document\s+)?$/i.test(previous)||token.toUpperCase()==="DPI"&&previous.endsWith("("))){add(token,palette.white,contextInk);i=end;continue;}
            add(token,base,contextInk);i=end;continue;
        }
        const ch=display[i];if(/[\/%+;.#:,·•…×°→–—-]/.test(ch))add(ch,palette.white,contextInk);else add(ch,base,contextInk);i++;
    }
    const markup=mask=>pieces.map(r=>'<font color="'+(mask?r.glow:r.face)+'">'+escape(r.value)+'</font>').join("");
    return {face:markup(false),mask:markup(true),pieces,faceMixed:pieces.some(r=>!equal(r.face,base)),glowColor:String(contextInk)};
}
