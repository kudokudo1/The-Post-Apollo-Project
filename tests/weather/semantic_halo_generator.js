"use strict";

// Deterministic vector halo derivative. Original assets are never rewritten.
function semanticHalo(source) {
    const star=/<g transform="translate\(([-\d.]+) ([-\d.]+)\)" fill="#ffffff" opacity="([\d.]+)">(?:<g transform="scale\([^)]+\)">[\s\S]*?<\/g><\/g>|(?:<circle[^>]*\/>|<path[^>]*\/>)<\/g>)/g;
    const matches=[...source.matchAll(star)];
    if(matches.length!==19)throw Error("Expected 19 stars, found "+matches.length);
    const body=source.replace(star,"").replace(/^<svg[^>]*>/,"").replace(/<\/svg>\s*$/,"").replace(/<title>[\s\S]*?<\/title>/g,"").replace(/<!--[\s\S]*?-->/g,"").replace(/fill="#100b19"/g,'fill="none"').replace(/stroke="#100b19"/g,'stroke="none"').trim();
    const copies=[];
    for(const [radius,opacity] of [[3.6,".035"],[1.6,".075"]]){
        for(let i=0;i<8;i++){const a=i*Math.PI/4;const x=Number((radius*Math.cos(a)).toFixed(3)),y=Number((radius*Math.sin(a)).toFixed(3));copies.push(`<use xlink:href="#semantic-ink" transform="translate(${x} ${y})" opacity="${opacity}"/>`);}
    }
    return `<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" viewBox="0 0 144 128" width="144" height="128">
<title>Independent semantic ink halo</title>
<!-- Recovered condition geometry, without background stars or dark chassis ink. Vector offset falloff, no filters. -->
<defs><g id="semantic-ink">
${body}
</g></defs>
${copies.join("\n")}
</svg>
`;
}
module.exports = { semanticHalo };
