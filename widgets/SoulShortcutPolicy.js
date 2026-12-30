// Apollo Engine shortcut vocabulary. Qt key constants are stable and Linux
// Command means Control, never Super/Meta. The owner alone executes actions.
// Pending commands are documented here but do not manufacture operations.
var Shift=0x02000000, Control=0x04000000, Alt=0x08000000
var Delete=0x01000007
function tool(id,label,available){return {id:id,label:label,available:available}}
function binding(key,modifiers) {
    if (modifiers===0) {
        switch(key){
        case 80:return {key:"P",kind:"tools",tools:[tool("1:1","Pencil",true)]}
        case 66:return {key:"B",kind:"tools",tools:[tool("1:2","Brush",true),tool("1:5","Effects / Decoration",false)]}
        case 69:return {key:"E",kind:"tools",tools:[tool("1:3","Eraser",true)]}
        case 86:return {key:"V",kind:"tools",tools:[tool("2:2","Bucket",true)]}
        case 71:return {key:"G",kind:"tools",tools:[tool("2:3","Gradient",true)]}
        case 87:return {key:"W",kind:"tools",tools:[tool("2:1","Wand",true)]}
        case 77:return {key:"M",kind:"tools",tools:[tool("2:0","Lasso",true)]}
        case 85:return {key:"U",kind:"tools",tools:[tool("3:1","Figure / Line",true),tool("3:4","Ruler / Protractor",false)]}
        case 84:return {key:"T",kind:"tools",tools:[tool("3:2","Text",false)]}
        case 74:return {key:"J",kind:"pending",label:"Distort"}
        case 75:return {key:"K",kind:"pending",label:"Move"}
        case 82:return {key:"R",kind:"pending",label:"Rotate view"}
        }
    } else if(modifiers===Control) {
        switch(key){
        case 90:return {key:"Ctrl+Z",kind:"command",action:"undoStroke"}
        case 89:return {key:"Ctrl+Y",kind:"command",action:"redoStroke"} // existing native alias
        case 67:return {key:"Ctrl+C",kind:"pending",label:"Copy"}
        case 86:return {key:"Ctrl+V",kind:"pending",label:"Paste"}
        case 88:return {key:"Ctrl+X",kind:"pending",label:"Cut"}
        case 84:return {key:"Ctrl+T",kind:"pending",label:"Scale / rotate"}
        case 71:return {key:"Ctrl+G",kind:"command",action:"createFolderForSelectedLayer",label:"New folder and insert layer"}
        case 69:return {key:"Ctrl+E",kind:"pending",label:"Merge below"}
        }
    } else if(modifiers===(Control|Shift)) {
        switch(key){
        case 90:return {key:"Ctrl+Shift+Z",kind:"command",action:"redoStroke"}
        case 84:return {key:"Ctrl+Shift+T",kind:"pending",label:"Free transform"}
        case 78:return {key:"Ctrl+Shift+N",kind:"pending",label:"New raster layer"}
        case 69:return {key:"Ctrl+Shift+E",kind:"pending",label:"Merge visible"}
        }
    } else if(modifiers===Alt && key===90) {
        return {key:"Alt+Z",kind:"command",action:"redoStroke"}
    } else if(modifiers===Shift && key===Delete) {
        return {key:"Shift+Delete",kind:"pending",label:"Delete outside selection"}
    } else if(modifiers===(Shift|Alt) && key===69) {
        return {key:"Shift+Alt+E",kind:"pending",label:"Merge selected"}
    }
    return null
}
function nextTool(entry,lastGroup,activeTool) {
    if(!entry ||entry.kind!=="tools"||!entry.tools.length)return null
    if(entry.tools.length===1||lastGroup!==entry.key)return entry.tools[0]
    var index=entry.tools.findIndex(t=>t.id===activeTool)
    return entry.tools[(index+1)%entry.tools.length]
}
function within(item,owner) {
    var node=item,depth=0
    while(node&&depth++<64){if(node===owner)return true;node=node.parent}
    return false
}
if(typeof module!=="undefined")module.exports={binding,nextTool,within,Shift,Control,Alt,Delete}
