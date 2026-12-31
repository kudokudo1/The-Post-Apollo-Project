// Shared actual shape/Hue footer packing, independent of picker mode.
function plan(width,gap=2) {
    const w=Math.max(0,width), minCell=10, normalCell=18, minHue=48;
    const inline=w>=4*14+3*gap+gap+minHue;
    const cell=inline?Math.max(14,Math.min(normalCell,Math.floor((w-minHue-4*gap)/4)))
        :Math.max(minCell,Math.min(normalCell,(w-3*gap)/4));
    const shapeWidth=inline?4*cell+3*gap:w;
    const rowHeight=inline?24:Math.max(18,Math.ceil(cell));
    return {inline,cell,shapeWidth,rowHeight,height:inline?rowHeight:rowHeight+gap+24};
}
// Existing pure helper API retained for adjacent source consumers.
function heightFor(available){return Math.max(0,Math.min(24,Math.floor(available-14)))>=18?Math.max(0,Math.min(24,Math.floor(available-14))):0;}
function shapeCell(width,height,gap){return height>0?Math.max(10,Math.min(height,(width-3*gap)/4)):0;}
// Measure the actual fixed footer's unguttered geometry before deciding
// vertical overflow. This avoids measuring a gutter-dependent viewport that
// changes its own width when overflow flips at a narrow breakpoint.
function footerHeight(width,availableHeight,channelCount) {
    if(width<18||availableHeight<48)return 0;
    const gap=2,cg=width<160?1:2,n=channelCount,minChannels=n*18+(n-1)*cg,hexDesired=width<148?42:50;
    const shared=width>=38+hexDesired+gap+minChannels,sw=Math.min(width,shared?36:50);
    const limit=availableHeight>=150&&shared?22:14,inlineClear=!shared&&sw>=30;
    const compact=sw<26||limit<=16,offset=compact?.25:.40;
    const side=Math.max(0,Math.min(limit,Math.floor((sw-(inlineClear?Math.max(8,Math.floor(sw*.23))+2:0)-(compact?2:4))/(1+offset))));
    const shift=Math.max(1,Math.round(side*offset)),pair=side+shift,bar=Math.max(8,Math.floor(side*.42));
    const swatch=inlineClear?Math.max(pair,bar)+(compact?2:4):pair+2+bar+(compact?2:4);
    const rw=Math.max(0,width-(shared?38:0)),hex=Math.min(rw,hexDesired),inlineChannels=rw>=hex+gap+minChannels;
    const cell=Math.max(18,Math.min(32,Math.floor(((inlineChannels?rw-hex-gap:rw)-(n-1)*cg)/n)));
    const field=cell<22?23:14,group=n*cell+(n-1)*cg;
    const groupHeight=field+(group>rw+.1?5:0),readout=inlineChannels?Math.max(field,groupHeight):14+gap+groupHeight;
    return shared?Math.max(swatch,readout):swatch+readout;
}
if(typeof module!=="undefined")module.exports={plan,heightFor,shapeCell,footerHeight};
