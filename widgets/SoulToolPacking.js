// Shared fit-first Soul tool geometry. Logical pixels, independent of paint or owner.
.pragma library
const minimumCell=16, maximumCell=22, spacing=2, padding=3, verticalPadding=5, gutter=17;
function packing(count, width, height, fixedMinimum, maxColumns, leading=0, compact=false){
        const gap=compact?1:spacing,inset=compact?3:verticalPadding;
        const w=Math.max(0,width-2*padding),h=Math.max(0,height-2*inset);
        let best=null;
        for(let cols=1;cols<=Math.min(Math.max(1,count-leading),maxColumns||count);cols++){
            const rows=leading+Math.ceil((count-leading)/cols);
            const cell=Math.floor(Math.min(maximumCell,(w-(cols-1)*gap)/cols,
                fixedMinimum?maximumCell:(h-(rows-1)*gap)/rows));
            if(cell<minimumCell)continue;
            const candidate={columns:cols,rows:rows,cell:cell,height:rows*(cell+gap)-gap+2*inset,spacing:gap,verticalPadding:inset};
            if(!best|| (fixedMinimum?rows<best.rows||rows===best.rows&&cell>best.cell:cell>best.cell||cell===best.cell&&rows<best.rows))best=candidate;
        }
        return best;
    }
function plan(counts,width,height,maxColumns,leadingRows,compressed=false){
        const gap=compressed?1:spacing,inset=compressed?3:verticalPadding;
        const compact=counts.map((count,i)=>packing(count,width,0,true,maxColumns?.[i],leadingRows?.[i]??0,compressed));
        const minimums=compact.map(p=>p?p.rows*(minimumCell+gap)-gap+2*inset:2*inset);
        const natural=compact.map(p=>p?p.height:2*inset);
        const minimumTotal=minimums.reduce((a,b)=>a+b,0);
        const naturalTotal=natural.reduce((a,b)=>a+b,0);
        const contentHeight=Math.max(height,minimumTotal);
        const fraction=Math.max(0,Math.min(1,(contentHeight-minimumTotal)/Math.max(1,naturalTotal-minimumTotal)));
        const heights=minimums.map((min,i)=>Math.floor(min+(natural[i]-min)*fraction));
        return {height:contentHeight,heights:heights,
            groups:counts.map((count,i)=>packing(count,width,heights[i],false,maxColumns?.[i],leadingRows?.[i]??0,compressed))};
    }

function complete(start,extent,offset,viewport){return extent>0&&start>=offset-.1&&start+extent<=offset+viewport+.1;}

// Pane 1 alone opts into surplus spacing after fit-first cell sizing. The
// compact leading tool group keeps its measured band; trailing groups share
// any remaining height without rescaling their chosen cell, row or columns.
// The final section boundary is exact even for fractional QML dimensions.
function distributeSurplus(layout, firstFlexible) {
    const heights=layout.heights.slice();
    const used=heights.reduce((a,b)=>a+b,0);
    const extra=Math.max(0,layout.height-used);
    const start=Math.max(0,Math.min(heights.length-1,firstFlexible));
    const count=heights.length-start;
    if(count>0&&extra>0) {
        for(let i=start;i<heights.length;i++)
            heights[i]+=extra*((i-start+1)/count)-extra*((i-start)/count);
    }
    return {height:heights.reduce((a,b)=>a+b,0),heights:heights,groups:layout.groups};
}

// P1's one-column rail is height-constrained by 21 individual controls.
// Spend the available band on square buttons before inter-row/group air.
// Wide rails keep the established two-/multi-column policy unchanged.
function paneOnePadding(width){return Math.max(0,Math.min(padding,Math.floor((width-minimumCell)/2)));}
function paneOnePlan(counts,width,height,leadingRows){
    if(width>=2*minimumCell+spacing+2*padding){
        const normal=plan(counts,width,height,null,leadingRows);
        // The new dedicated leading Camera row may need existing compact
        // 1px row gap/3px inset to retain fit at 76x220. Never shrink tools
        // below the native minimum; only consume spare air before overflow.
        const compact=leadingRows?.some(Boolean)&&normal.height>height?plan(counts,width,height,null,leadingRows,true):normal;
        return distributeSurplus(compact,1);
    }
    const rowGap=1, inset=3;
    const cap=Math.max(0,Math.min(32,Math.floor(width-2*paneOnePadding(width))));
    const rows=counts.reduce((a,b)=>a+b,0);
    const overhead=counts.reduce((a,b)=>a+Math.max(0,b-1)*rowGap+2*inset,0);
    const cell=Math.min(cap,Math.max(minimumCell,Math.floor((height-overhead)/Math.max(1,rows))));
    const groups=counts.map(count=>({columns:1,rows:count,cell:cell,spacing:rowGap,verticalPadding:inset,
        height:count*cell+Math.max(0,count-1)*rowGap+2*inset}));
    const heights=groups.map(g=>g.height);
    return distributeSurplus({height:Math.max(height,heights.reduce((a,b)=>a+b,0)),heights:heights,groups:groups},1);
}
