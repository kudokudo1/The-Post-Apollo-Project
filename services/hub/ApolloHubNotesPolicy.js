.pragma library

// B8: compact, local-only personal notes. Not The Study, Forest, Hospital,
// or an app-wide knowledge database. Only explicit UI actions mutate notes.
var MAX_NOTES = 100;
var MAX_TITLE_LENGTH = 120;
var MAX_BODY_LENGTH = 65536;
var MAX_FILE_LENGTH = 1048576;
var MAX_NEXT_ID = 1000000000;
var MAX_REVISION = 1000000000;
var MAX_PREVIEW_LENGTH = 160;
var MAX_FOLDERS = 100;
var MAX_FOLDER_DEPTH = 8;
var MAX_FOLDER_NAME = 80;
var MAX_TAGS = 12;
var MAX_TAG_LENGTH = 32;
var MAX_LINKS = 32;

function emptyDocument() {
    return {version:1, nextId:1, notes:[]};
}

function integerInRange(value, low, high) {
    return typeof value === "number" && isFinite(value)
           && Math.floor(value) === value && value >= low && value <= high;
}

function validTitle(value) {
    return typeof value === "string" && value.length > 0
           && value.length <= MAX_TITLE_LENGTH && value.trim() === value
           && !/[\x00-\x1f\x7f]/.test(value);
}

function inputTitle(value) {
    if (typeof value !== "string") return "";
    var result = value.trim();
    return validTitle(result) ? result : "";
}

function validBodyForLimit(value,maximum) {
    return (maximum===65536 || maximum===1048576) && typeof value==="string" && value.length<=maximum
        && !/[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]/.test(value);
}

function validBody(value) {
    // Multiline notes permit LF and tabs, not embedded control characters.
    return typeof value === "string" && value.length <= MAX_BODY_LENGTH
           && !/[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]/.test(value);
}

function inputBody(value) {
    if (typeof value !== "string") return null;
    var normalized = value.replace(/\r\n?/g, "\n");
    return validBody(normalized) ? normalized : null;
}

function validNote(note) {
    return !!note && typeof note === "object" && !Array.isArray(note)
        && typeof note.id === "string" && /^n[1-9][0-9]*$/.test(note.id)
        && integerInRange(Number(note.id.slice(1)),1,MAX_NEXT_ID)
        && validTitle(note.title) && validBody(note.body)
        && integerInRange(note.revision,1,MAX_REVISION)
        && integerInRange(note.createdAtMs,1,Number.MAX_SAFE_INTEGER)
        && integerInRange(note.updatedAtMs,note.createdAtMs,Number.MAX_SAFE_INTEGER);
}

function validFolderName(value) {
    return typeof value === "string" && value.length > 0 &&
        value.length <= MAX_FOLDER_NAME && value.trim() === value &&
        !/[\x00-\x1f\x7f\/\\]/.test(value) && value !== "." && value !== "..";
}
function folderById(folders,id) {
    if (!Array.isArray(folders) || typeof id !== "string") return null;
    return folders.find(function(f) {return f.id===id;}) || null;
}
function folderDepth(folders,id) {
    var seen=Object.create(null), depth=0;
    while (id!==null) {
        if (typeof id!=="string" || seen[id]) return -1;
        seen[id]=true;
        var f=folderById(folders,id);
        if (!f || ++depth>MAX_FOLDER_DEPTH) return -1;
        id=f.parentId;
    }
    return depth;
}
function validFolderTarget(doc,id) {
    return id===null || (doc.version>=2 && folderById(doc.folders,id)!==null);
}
function validateFolders(doc) {
    if (!integerInRange(doc.nextFolderId,1,MAX_NEXT_ID) ||
            !Array.isArray(doc.folders) || doc.folders.length>MAX_FOLDERS)
        return {ok:false,reason:"INVALID_FOLDERS"};
    var ids=Object.create(null), siblings=Object.create(null), maxId=0;
    for (var i=0;i<doc.folders.length;++i) {
        var f=doc.folders[i];
        if (!f || typeof f!=="object" || typeof f.id!=="string" ||
                !/^f[1-9][0-9]*$/.test(f.id) ||
                !integerInRange(Number(f.id.slice(1)),1,MAX_NEXT_ID) ||
                !validFolderName(f.name) ||
                !integerInRange(f.revision,1,MAX_REVISION) ||
                (f.parentId!==null && typeof f.parentId!=="string"))
            return {ok:false,reason:"INVALID_FOLDER"};
        var key=JSON.stringify([f.parentId,f.name.toLowerCase()]);
        if (ids[f.id] || siblings[key]) return {ok:false,reason:"DUPLICATE_FOLDER"};
        ids[f.id]=true; siblings[key]=true;
        maxId=Math.max(maxId,Number(f.id.slice(1)));
    }
    if (maxId>=doc.nextFolderId) return {ok:false,reason:"FOLDER_SEQUENCE_REWIND"};
    for (var j=0;j<doc.folders.length;++j)
        if (folderDepth(doc.folders,doc.folders[j].id)<1)
            return {ok:false,reason:"INVALID_FOLDER_TREE"};
    return {ok:true,reason:""};
}
function validTag(tag) {
    return typeof tag==="string" && tag.length>0 && tag.length<=MAX_TAG_LENGTH &&
        tag.trim()===tag && tag.toLowerCase()===tag &&
        !/[\x00-\x1f\x7f,#]/.test(tag);
}
function validTags(tags) {
    if (!Array.isArray(tags) || tags.length>MAX_TAGS) return false;
    var seen=Object.create(null);
    for (var i=0;i<tags.length;i++) {
        if (!validTag(tags[i]) || seen[tags[i]]) return false;
        seen[tags[i]]=true;
    }
    return true;
}
function parseTags(text) {
    if (typeof text!=="string" || text.length>512) return null;
    if (!text.trim()) return [];
    var tags=text.split(",").map(function(t){return t.trim().toLowerCase();});
    return validTags(tags)?tags:null;
}
function validLinkIds(ids,sourceId) {
    if (!Array.isArray(ids) || ids.length>MAX_LINKS) return false;
    var seen=Object.create(null);
    for (var i=0;i<ids.length;i++) {
        var id=ids[i];
        if (typeof id!=="string" || !/^n[1-9][0-9]*$/.test(id) ||
                !integerInRange(Number(id.slice(1)),1,MAX_NEXT_ID) ||
                id===sourceId || seen[id]) return false;
        seen[id]=true;
    }
    return true;
}
function validate(doc) {
    if (!doc || typeof doc !== "object" || Array.isArray(doc))
        return {ok:false,reason:"INVALID_DOCUMENT"};
    if (doc.version !== 1 && doc.version !== 2 && doc.version !== 3 && doc.version !== 4)
        return {ok:false,reason:"UNSUPPORTED_VERSION"};
    if (doc.version>=2) {
        var folderCheck=validateFolders(doc);
        if (!folderCheck.ok) return folderCheck;
    }
    if (!integerInRange(doc.nextId,1,MAX_NEXT_ID))
        return {ok:false,reason:"INVALID_SEQUENCE"};
    if (!Array.isArray(doc.notes) || doc.notes.length > MAX_NOTES)
        return {ok:false,reason:"INVALID_NOTES"};
    var seen = {};
    var maxId = 0;
    for (var i=0;i<doc.notes.length;++i) {
        var note = doc.notes[i];
        if (!validNote(note))
            return {ok:false,reason:"INVALID_NOTE"};
        if (doc.version>=2 && !validFolderTarget(doc,note.folderId))
            return {ok:false,reason:"INVALID_NOTE_FOLDER"};
        if (doc.version>=3 && (typeof note.favorite!=="boolean" || !validTags(note.tags)))
            return {ok:false,reason:"INVALID_NOTE_METADATA"};
        if (doc.version===4 && !validLinkIds(note.links,note.id))
            return {ok:false,reason:"INVALID_NOTE_LINKS"};
        if (Object.prototype.hasOwnProperty.call(seen,note.id))
            return {ok:false,reason:"DUPLICATE_ID"};
        seen[note.id] = true;
        maxId = Math.max(maxId,Number(note.id.slice(1)));
    }
    if (doc.version===4 && doc.notes.some(function(n){return n.links.some(function(id){return !Object.prototype.hasOwnProperty.call(seen,id);});}))
        return {ok:false,reason:"UNKNOWN_LINK_TARGET"};
    if (maxId >= doc.nextId)
        return {ok:false,reason:"SEQUENCE_REWIND"};
    return {ok:true,reason:""};
}

function clone(doc) {
    var result={version:doc.version,nextId:doc.nextId,notes:doc.notes.map(function(n) {
        var row={id:n.id,title:n.title,body:n.body,revision:n.revision,
                createdAtMs:n.createdAtMs,updatedAtMs:n.updatedAtMs};
        if (doc.version>=2) row.folderId=n.folderId;
        if (doc.version>=3) {row.favorite=n.favorite; row.tags=n.tags.slice();}
        if (doc.version===4) row.links=n.links.slice();
        return row;
    })};
    if (doc.version>=2) {
        result.nextFolderId=doc.nextFolderId;
        result.folders=doc.folders.map(function(f) {return {id:f.id,name:f.name,parentId:f.parentId,revision:f.revision};});
    }
    return result;
}

function parse(raw) {
    if (typeof raw !== "string" || raw.length === 0
            || raw.length > MAX_FILE_LENGTH)
        return {ok:false,reason:"INVALID_FILE"};
    var doc;
    try { doc = JSON.parse(raw); }
    catch (e) { return {ok:false,reason:"INVALID_JSON"}; }
    var check=validate(doc);
    return check.ok ? {ok:true,reason:"",document:clone(doc)} : check;
}

// Use the exact same serialization for admission and the single writer.
// Never create a file that the current reader will reject on next launch.
function serialize(doc) {
    var raw = JSON.stringify(doc,null,2) + "\n";
    return raw.length <= MAX_FILE_LENGTH ? raw : null;
}

function create(doc,titleValue,bodyValue,nowMs,folderId) {
    var check=validate(doc);
    if (!check.ok) return check;
    if (folderId===undefined) folderId=null;
    if (!validFolderTarget(doc,folderId)) return {ok:false,reason:"UNKNOWN_FOLDER"};
    var title=inputTitle(titleValue);
    var body=inputBody(bodyValue);
    if (!title) return {ok:false,reason:"INVALID_TITLE"};
    if (body === null) return {ok:false,reason:"INVALID_BODY"};
    if (!integerInRange(nowMs,1,Number.MAX_SAFE_INTEGER))
        return {ok:false,reason:"INVALID_TIME"};
    if (doc.notes.length>=MAX_NOTES) return {ok:false,reason:"CAPACITY"};
    if (doc.nextId>=MAX_NEXT_ID) return {ok:false,reason:"ID_EXHAUSTED"};
    var next=clone(doc);
    next.notes.push({id:"n"+next.nextId,title:title,body:body,revision:1,
                     createdAtMs:nowMs,updatedAtMs:nowMs});
    if (next.version>=2) next.notes[next.notes.length-1].folderId=folderId;
    if (next.version>=3) {next.notes[next.notes.length-1].favorite=false; next.notes[next.notes.length-1].tags=[];}
    if (next.version===4) next.notes[next.notes.length-1].links=[];
    next.nextId++;
    if (serialize(next) === null) return {ok:false,reason:"NOTEBOOK_CAPACITY"};
    return {ok:true,reason:"",document:next};
}

function update(doc,id,expectedRevision,titleValue,bodyValue,nowMs) {
    var check=validate(doc);
    if (!check.ok) return check;
    if (typeof id !== "string") return {ok:false,reason:"UNKNOWN_ID"};
    var index=doc.notes.findIndex(function(n) { return n.id===id; });
    if (index<0) return {ok:false,reason:"UNKNOWN_ID"};
    var current=doc.notes[index];
    if (!integerInRange(expectedRevision,1,MAX_REVISION)
            || current.revision !== expectedRevision)
        return {ok:false,reason:"STALE_REVISION"};
    var title=inputTitle(titleValue);
    var body=inputBody(bodyValue);
    if (!title) return {ok:false,reason:"INVALID_TITLE"};
    if (body===null) return {ok:false,reason:"INVALID_BODY"};
    if (current.title===title && current.body===body)
        return {ok:false,reason:"NO_CHANGE"};
    if (!integerInRange(nowMs,current.updatedAtMs,Number.MAX_SAFE_INTEGER))
        return {ok:false,reason:"INVALID_TIME"};
    if (current.revision>=MAX_REVISION)
        return {ok:false,reason:"REVISION_EXHAUSTED"};
    var next=clone(doc);
    next.notes[index]={id:current.id,title:title,body:body,
                       revision:current.revision+1,
                       createdAtMs:current.createdAtMs,updatedAtMs:nowMs};
    if (next.version>=2) next.notes[index].folderId=current.folderId;
    if (next.version>=3) {next.notes[index].favorite=current.favorite; next.notes[index].tags=current.tags.slice();}
    if (next.version===4) next.notes[index].links=current.links.slice();
    if (serialize(next) === null) return {ok:false,reason:"NOTEBOOK_CAPACITY"};
    return {ok:true,reason:"",document:next};
}

function remove(doc,id,expectedRevision,confirmed) {
    var check=validate(doc);
    if (!check.ok) return check;
    if (typeof id !== "string") return {ok:false,reason:"UNKNOWN_ID"};
    var index=doc.notes.findIndex(function(n) { return n.id===id; });
    if (index<0) return {ok:false,reason:"UNKNOWN_ID"};
    if (!integerInRange(expectedRevision,1,MAX_REVISION)
            || doc.notes[index].revision!==expectedRevision)
        return {ok:false,reason:"STALE_REVISION"};
    if (confirmed!==true)
        return {ok:false,reason:"CONFIRM_REQUIRED"};
    if (doc.version===4 && (doc.notes[index].links.length || doc.notes.some(function(n){return n.links.indexOf(id)>=0;})))
        return {ok:false,reason:"UNLINK_NOTE_FIRST"};
    var next=clone(doc);
    next.notes.splice(index,1);
    return {ok:true,reason:"",document:next};
}

// Upgrade only on the first explicit folder creation. Loading v1 never
// rewrites the source. An older reader refuses v2 rather than dropping folders.
function folderResult(next) {
    var check=validate(next);
    if (!check.ok) return check;
    if (serialize(next)===null) return {ok:false,reason:"NOTEBOOK_CAPACITY"};
    return {ok:true,reason:"",document:next};
}
function createFolder(doc,parentId,name) {
    var check=validate(doc);
    if (!check.ok) return check;
    if (typeof name!=="string" || !validFolderName(name.trim()))
        return {ok:false,reason:"INVALID_FOLDER_NAME"};
    name=name.trim();
    if (!validFolderTarget(doc,parentId)) return {ok:false,reason:"UNKNOWN_FOLDER"};
    var next=clone(doc);
    if (next.version===1) {
        next.version=2; next.nextFolderId=1; next.folders=[];
        next.notes.forEach(function(n) {n.folderId=null;});
    }
    if (next.folders.length>=MAX_FOLDERS) return {ok:false,reason:"FOLDER_CAPACITY"};
    if (next.nextFolderId>=MAX_NEXT_ID) return {ok:false,reason:"FOLDER_ID_EXHAUSTED"};
    if (folderDepth(next.folders,parentId)>=MAX_FOLDER_DEPTH)
        return {ok:false,reason:"FOLDER_DEPTH_LIMIT"};
    next.folders.push({id:"f"+next.nextFolderId++,name:name,parentId:parentId,revision:1});
    return folderResult(next);
}
function renameFolder(doc,id,expectedRevision,name) {
    var check=validate(doc);
    if (!check.ok) return check;
    var current=folderById(doc.folders,id);
    if (!current) return {ok:false,reason:"UNKNOWN_FOLDER"};
    if (current.revision!==expectedRevision) return {ok:false,reason:"STALE_REVISION"};
    if (typeof name!=="string" || !validFolderName(name.trim()))
        return {ok:false,reason:"INVALID_FOLDER_NAME"};
    if (current.name===name.trim()) return {ok:false,reason:"NO_CHANGE"};
    if (current.revision>=MAX_REVISION) return {ok:false,reason:"REVISION_EXHAUSTED"};
    var next=clone(doc), row=folderById(next.folders,id);
    row.name=name.trim(); row.revision++;
    return folderResult(next);
}
function removeFolder(doc,id,expectedRevision,confirmed) {
    var check=validate(doc);
    if (!check.ok) return check;
    var current=folderById(doc.folders,id);
    if (!current) return {ok:false,reason:"UNKNOWN_FOLDER"};
    if (current.revision!==expectedRevision) return {ok:false,reason:"STALE_REVISION"};
    if (confirmed!==true) return {ok:false,reason:"CONFIRM_REQUIRED"};
    if (doc.notes.some(function(n) {return n.folderId===id;}) ||
            doc.folders.some(function(f) {return f.parentId===id;}))
        return {ok:false,reason:"FOLDER_NOT_EMPTY"};
    var next=clone(doc);
    next.folders=next.folders.filter(function(f) {return f.id!==id;});
    return folderResult(next);
}
function moveNote(doc,id,expectedRevision,folderId,nowMs) {
    var check=validate(doc);
    if (!check.ok) return check;
    if (!validFolderTarget(doc,folderId)) return {ok:false,reason:"UNKNOWN_FOLDER"};
    var index=doc.notes.findIndex(function(n) {return n.id===id;});
    if (index<0) return {ok:false,reason:"UNKNOWN_ID"};
    var current=doc.notes[index];
    if (current.revision!==expectedRevision) return {ok:false,reason:"STALE_REVISION"};
    if ((current.folderId||null)===folderId) return {ok:false,reason:"NO_CHANGE"};
    if (current.revision>=MAX_REVISION) return {ok:false,reason:"REVISION_EXHAUSTED"};
    if (!integerInRange(nowMs,current.updatedAtMs,Number.MAX_SAFE_INTEGER))
        return {ok:false,reason:"INVALID_TIME"};
    var next=clone(doc);
    next.notes[index].folderId=folderId;
    next.notes[index].revision++;
    next.notes[index].updatedAtMs=nowMs;
    return folderResult(next);
}
// Metadata upgrades are explicit. Older readers fail closed on v3.
function setNoteMetadata(doc,id,expectedRevision,tags,favorite,nowMs) {
    var check=validate(doc);
    if (!check.ok) return check;
    if (!validTags(tags) || typeof favorite!=="boolean")
        return {ok:false,reason:"INVALID_NOTE_METADATA"};
    var index=doc.notes.findIndex(function(n){return n.id===id;});
    if (index<0) return {ok:false,reason:"UNKNOWN_ID"};
    var current=doc.notes[index];
    if (current.revision!==expectedRevision) return {ok:false,reason:"STALE_REVISION"};
    if ((current.favorite===true)===favorite && JSON.stringify(current.tags||[])===JSON.stringify(tags))
        return {ok:false,reason:"NO_CHANGE"};
    if (current.revision>=MAX_REVISION) return {ok:false,reason:"REVISION_EXHAUSTED"};
    if (!integerInRange(nowMs,current.updatedAtMs,Number.MAX_SAFE_INTEGER))
        return {ok:false,reason:"INVALID_TIME"};
    var next=clone(doc);
    if (next.version===1) {
        next.nextFolderId=1; next.folders=[];
        next.notes.forEach(function(n){n.folderId=null;});
    }
    if (next.version<3) {
        next.version=3;
        next.notes.forEach(function(n){n.favorite=false; n.tags=[];});
    }
    next.notes[index].tags=tags.slice();
    next.notes[index].favorite=favorite;
    next.notes[index].revision++;
    next.notes[index].updatedAtMs=nowMs;
    return folderResult(next);
}
// A relationship is directed and belongs to its source note revision.
// Backlinks are derived from the same edges, never independently written.
function setNoteLinks(doc,id,expectedRevision,links,nowMs) {
    var check=validate(doc);
    if (!check.ok) return check;
    if (!validLinkIds(links,id)) return {ok:false,reason:"INVALID_NOTE_LINKS"};
    var index=doc.notes.findIndex(function(n){return n.id===id;});
    if (index<0) return {ok:false,reason:"UNKNOWN_ID"};
    var current=doc.notes[index];
    if (current.revision!==expectedRevision) return {ok:false,reason:"STALE_REVISION"};
    if (links.some(function(target){return !doc.notes.some(function(n){return n.id===target;});}))
        return {ok:false,reason:"UNKNOWN_LINK_TARGET"};
    if (JSON.stringify(current.links||[])===JSON.stringify(links)) return {ok:false,reason:"NO_CHANGE"};
    if (current.revision>=MAX_REVISION) return {ok:false,reason:"REVISION_EXHAUSTED"};
    if (!integerInRange(nowMs,current.updatedAtMs,Number.MAX_SAFE_INTEGER))
        return {ok:false,reason:"INVALID_TIME"};
    var next=clone(doc);
    if (next.version===1) {
        next.nextFolderId=1; next.folders=[];
        next.notes.forEach(function(n){n.folderId=null;});
    }
    if (next.version<3) next.notes.forEach(function(n){n.favorite=false;n.tags=[];});
    if (next.version<4) {
        next.version=4;
        next.notes.forEach(function(n){n.links=[];});
    }
    next.notes[index].links=links.slice();
    next.notes[index].revision++;
    next.notes[index].updatedAtMs=nowMs;
    return folderResult(next);
}
function relationshipRows(items,id,mode,query) {
    if (!Array.isArray(items) || typeof query!=="string" || query.length>160 ||
            ["related","all"].indexOf(mode)<0) return [];
    var source=items.find(function(n){return n.id===id;});
    if (!source) return [];
    var outgoing=source.links||[], term=query.trim().toLowerCase();
    return items.filter(function(n){return n.id!==id;}).map(function(n){
        return {id:n.id,title:n.title,folderId:n.folderId,
            outgoing:outgoing.indexOf(n.id)>=0,incoming:(n.links||[]).indexOf(id)>=0};
    }).filter(function(n){
        return (mode==="all" || n.outgoing || n.incoming) && (!term || n.title.toLowerCase().indexOf(term)>=0);
    }).sort(function(a,b){
        return Number(b.outgoing||b.incoming)-Number(a.outgoing||a.incoming) || a.title.localeCompare(b.title) || a.id.localeCompare(b.id);
    });
}
function folderPath(folders,id) {
    var parts=[], count=0;
    while (id!==null && id!=="" && count++<MAX_FOLDER_DEPTH) {
        var f=folderById(folders,id);
        if (!f) return "NOTES";
        parts.unshift(f.name); id=f.parentId;
    }
    return ["NOTES"].concat(parts).join(" / ");
}
function folderRows(items,folders,parentId) {
    return folders.filter(function(f) {return f.parentId===parentId;})
        .sort(function(a,b) {return a.name.localeCompare(b.name)||a.id.localeCompare(b.id);})
        .map(function(f) {return {kind:"folder",id:f.id,title:f.name,
            preview:f.total+" NOTES // "+f.children+" FOLDERS"};})
        .concat(items.filter(function(n) {return n.folderId===parentId;}));
}
function displayList(storageState,doc,issue) {
    var allowed=["ready","empty","unchecked","loading","saving","error","unsupported"];
    var state=allowed.indexOf(storageState)>=0 ? storageState : "error";
    var usable=(state==="ready" || state==="empty" || state==="saving")
               && validate(doc).ok;
    var items=usable ? doc.notes.map(function(n) {
        var preview=n.body.replace(/\s+/g," ").trim().slice(0,MAX_PREVIEW_LENGTH);
        return {id:n.id,title:n.title,preview:preview,revision:n.revision,
                updatedAtMs:n.updatedAtMs,folderId:doc.version>=2?n.folderId:null,
                favorite:doc.version>=3?n.favorite:false,tags:doc.version>=3?n.tags.slice():[],links:doc.version===4?n.links.slice():[]};
    }) : [];
    var folders=usable && doc.version>=2 ? doc.folders.map(function(f) {
        var count=0;
        for (var i=0;i<doc.notes.length;++i) {
            var id=doc.notes[i].folderId;
            while (id!==null) {
                if (id===f.id) {count++; break;}
                id=folderById(doc.folders,id).parentId;
            }
        }
        return {id:f.id,name:f.name,parentId:f.parentId,revision:f.revision,total:count,
            children:doc.folders.filter(function(x){return x.parentId===f.id;}).length};
    }) : [];
    items.sort(function(a,b) {
        return b.updatedAtMs-a.updatedAtMs || b.revision-a.revision
               || a.id.localeCompare(b.id);
    });
    return {
        state:state,
        writable:state==="ready" || state==="empty",
        error:state==="error" || state==="unsupported"
              ? String(issue || "STORAGE_UNAVAILABLE").slice(0,80) : "",
        total:items.length,
        items:items,folders:folders
    };
}

// Search confirmed bodies, not truncated previews. Return compact rows only.
function search(storageState,doc,query,favoritesOnly) {
    var listing=displayList(storageState,doc,"");
    if (typeof query !== "string" || query.length > 160) return [];
    var term=query.trim().toLowerCase();
    var candidates=listing.items.filter(function(n){return favoritesOnly!==true || n.favorite===true;});
    if (!term || !candidates.length) return candidates;
    var matched=Object.create(null);
    doc.notes.forEach(function(n) {
        var tags=n.tags||[];
        if (term.charAt(0)==="#") {
            if (tags.indexOf(term.slice(1).trim())>=0) matched[n.id]=true;
        } else if (n.title.toLowerCase().indexOf(term)>=0 || n.body.toLowerCase().indexOf(term)>=0 ||
                tags.some(function(t){return t.indexOf(term)>=0;})) matched[n.id]=true;
    });
    return candidates.filter(function(n) { return matched[n.id]===true; });
}

// Limited inert Markdown preview. Only fixed tags; never interpret user HTML,
// images, links or commands. Original source is never changed.
function escapePreview(s) {
    return s.replace(/&/g,"&amp;").replace(/</g,"&lt;")
            .replace(/>/g,"&gt;").replace(/"/g,"&quot;")
            .replace(/'/g,"&#39;");
}

function previewInline(line) {
    var re=/(\x60[^\x60]+\x60|\*\*[^*]+\*\*|\*[^*]+\*)/g;
    var out="", last=0, m;
    while ((m=re.exec(line))!==null) {
        out+=escapePreview(line.slice(last,m.index));
        var t=m[0], bold=t.slice(0,2)==="**", code=t.charAt(0)==="\x60";
        var tag=code?"code":bold?"b":"i", n=bold?2:1;
        out+="<"+tag+">"+escapePreview(t.slice(n,-n))+"</"+tag+">";
        last=re.lastIndex;
    }
    return out+escapePreview(line.slice(last));
}

// Shared inert rendering core. Consumer limits are applied by the public wrappers.
function renderDocumentMarkup(body) {
    var lines=body.split("\n"), out=[], fenced=false;
    lines.forEach(function(line) {
        if (/^\s*\x60\x60\x60/.test(line)) {
            out.push(fenced?"</pre>":"<pre>"); fenced=!fenced; return;
        }
        if (fenced) { out.push(escapePreview(line)+"\n"); return; }
        var heading=/^(#{1,6})\s+(.+)$/.exec(line);
        if (heading) {
            var tag="h"+heading[1].length;
            out.push("<"+tag+">"+previewInline(heading[2])+"</"+tag+">");
        } else if (/^\s*([-*_])(?:\s*\1){2,}\s*$/.test(line)) out.push("<hr>");
        else if (/^\s*[-*+]\s+/.test(line))
            out.push("<p>• "+previewInline(line.replace(/^\s*[-*+]\s+/,""))+"</p>");
        else if (/^>\s?/.test(line))
            out.push("<blockquote>"+previewInline(line.replace(/^>\s?/,""))+"</blockquote>");
        else out.push(line.length?"<p>"+previewInline(line)+"</p>":"<br>");
    });
    if (fenced) out.push("</pre>");
    return out.join("");
}

// Existing Notes API: retain its historical preview limit and output.
function markdownPreview(body) {
    if (typeof body !== "string" || body.length > MAX_BODY_LENGTH) return "";
    return renderDocumentMarkup(body);
}

// Read-only source documents use a separate display bound, not the Notes write limit.
// The knowledge backend independently enforces its 2 MiB UTF-8 source limit and hash.
function knowledgeMarkdownPreview(body) {
    if (typeof body !== "string" || body.length > 2097152) return null;
    return renderDocumentMarkup(body);
}

function boundedMarkdownPreview(body) {
    if (!validBodyForLimit(body,1048576)) return "";
    if (body.length<=MAX_BODY_LENGTH) return markdownPreview(body);
    var end=MAX_BODY_LENGTH;
    var last=body.charCodeAt(end-1);
    if (last>=0xd800 && last<=0xdbff) end--;
    return "<p><b>PREVIEW EXCERPT ONLY // SOURCE AND EXPORT CONTAIN FULL DOCUMENT</b></p>"+
        markdownPreview(body.slice(0,end));
}

function detail(storageState,doc,id) {
    if ((storageState!=="ready" && storageState!=="empty")
            || !validate(doc).ok || typeof id!=="string")
        return null;
    var note=doc.notes.find(function(n) { return n.id===id; });
    return note ? {id:note.id,title:note.title,body:note.body,
                   revision:note.revision,updatedAtMs:note.updatedAtMs,folderId:doc.version>=2?note.folderId:null,
                   favorite:doc.version>=3?note.favorite:false,tags:doc.version>=3?note.tags.slice():[],links:doc.version===4?note.links.slice():[]} : null;
}

 
// Local operator resource selection only: no bodies, previews, paths or grants.
function aiSelection(storageState, doc, sourceHash, busy) {
    if (busy !== false || storageState !== "ready"
            || typeof sourceHash !== "string" || !/^[0-9a-f]{64}$/.test(sourceHash)
            || !validate(doc).ok)
        return null;
    return {sourceHash:sourceHash, notes:doc.notes.map(function(n) {
        return {id:n.id,title:n.title,revision:n.revision};
    })};
}
