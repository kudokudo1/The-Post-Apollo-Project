// Export-only source filter. The board hierarchy remains intact so an
// excluded clip base suppresses its clipped dependents, never retargets.
function exportLayers(layers,excludedIds=[]){return (layers??[]).filter(l=>l.draftLayer!==true&&!excludedIds.includes(l.id));}
if(typeof module!=="undefined")module.exports={exportLayers};
