import QtQuick
import Quickshell

// Adapter for the actual existing editor, admitted only to N3d synthetic fixtures.
// Compact catalog only; exactly one body cache; never mount in the live shell.
Scope {
    id: adapter
    readonly property bool asyncNotebook: true
    readonly property int maxBodyLength: 1048576
    readonly property bool liveWriteReady: false
    property string fixturePath: ""
    property string phase: ""
    property bool readbackLocked: false
    readonly property bool pagedNotebook: true
    property var page: ({folder:null,mode:"folder",query:"",favorites:false,after:0})
    property var pageHistory: []
    property var nextAfter: null
    property var relationPage: null
    property var relationHistory: []
    property var relationNext: null
    property var relationItems: []
    property int relationRevision: 0
    readonly property bool busy: phase !== "" || bridge.busy
    readonly property bool reloadAvailable: !busy && fixturePath!==""
    readonly property bool relationReloadAvailable: !busy && snapshot.writable
    property int repeatSequence:0
    property var reloadLifecycle: ({phase:"idle",progress:-1,request:0})
    property var relationLifecycle: ({phase:"idle",progress:-1,request:0})
    function finishRead(kind,result) {
        if (kind==="reload" && reloadLifecycle.phase==="running")
            reloadLifecycle={phase:result,progress:-1,request:reloadLifecycle.request};
        if (kind==="relations" && relationLifecycle.phase==="running")
            relationLifecycle={phase:result,progress:-1,request:relationLifecycle.request};
    }
    property string lastRejection: ""
    property var snapshot: ({state:"loading",writable:false,error:"",items:[],folders:[],total:0})
    property var cachedDetail: null
    property var intent: null
    property string readId: ""
    property int searchRevision: 0
    signal detailReady(string id,var detail)

    function publish(state,view,reason) {
        const previous=snapshot;
        const items=view ? view.items : previous.items;
        const folders=view ? view.folders : previous.folders;
        snapshot={state:state,writable:(state==="ready"||state==="empty")&&!bridge.writeLocked&&!readbackLocked,
            error:reason||"",items:items,folders:folders,total:view ? view.total : previous.total};
    }
    function fail(reason) {
        const wasRead=phase==="detail", id=readId;
        finishRead(phase,"failure");
        if (phase==="readback" || (phase==="write" && bridge.writeLocked)) readbackLocked=true;
        phase=""; intent=null; readId="";
        lastRejection=reason||"RESULT_NOT_CONFIRMED";
        publish("error",null,lastRejection);
        if (wasRead) detailReady(id,null);
    }
    function attach(path) {
        if (fixturePath!=="" || busy || !/^\/tmp\/pa-notes-n3d-[A-Za-z0-9_]+\/notes\.db$/.test(path)) return false;
        fixturePath=path;
        return reloadFromDisk();
    }
    function view(id,nextPhase) {
        phase=nextPhase;
        if (!bridge.request(fixturePath,"editorPage",{ident:id,folder:page.folder,mode:page.mode,query:page.query,favorites:page.favorites,after:page.after})) {
            fail("READ_NOT_STARTED"); return false;
        }
        return true;
    }
    function reloadFromDisk() {
        if (busy || fixturePath==="") return false;
        invalidateRelations();
        cachedDetail=null;
        reloadLifecycle={phase:"running",progress:-1,request:++repeatSequence};
        publish("loading",null,"");
        return view(null,"reload");
    }
    function getNote(id) {return cachedDetail && cachedDetail.id===id ? cachedDetail:null;}
    function requestDetail(id) {
        if (busy || !snapshot.writable || !/^n[1-9][0-9]{0,9}$/.test(id)) return false;
        readId=id;
        return view(id,"detail");
    }
    function invalidateRelations() {
        relationPage=null;relationItems=[];relationHistory=[];relationNext=null;relationRevision++;
        relationLifecycle={phase:"idle",progress:-1,request:relationLifecycle.request};
    }
    function setPage(folder,mode,query,fav) {
        if (busy || !snapshot.writable) return false;
        page={folder:folder,mode:mode,query:query,favorites:fav,after:0};
        pageHistory=[];nextAfter=null;searchRevision++;
        return view(null,"page");
    }
    function requestFolder(folder) {return setPage(folder,"folder","",false);}
    function requestGraph() {return setPage(null,"graph","",false);}
    function requestSearch(query,fav) {return setPage(null,"search",query,fav);}
    function searchMatches(query,fav) {return page.mode==="search" && page.query===query && page.favorites===fav && !busy && snapshot.writable;}
    function folderMatches(folder) {return page.mode==="folder" && page.folder===folder && !busy && snapshot.writable;}
    function cachedSearch(query,fav) {return searchMatches(query,fav)?snapshot.items:[];}
    function searchNotes(query) {return cachedSearch(query,false);}
    function searchFavorites(query) {return cachedSearch(query,true);}
    function turnPage(direction) {
        if (busy || !snapshot.writable) return false;
        let cursor=0;
        if (direction>0 && nextAfter!==null) {
            cursor=nextAfter;pageHistory=pageHistory.concat([page.after]);
        } else if (direction<0 && pageHistory.length) {
            cursor=pageHistory[pageHistory.length-1];pageHistory=pageHistory.slice(0,-1);
        } else return false;
        page=Object.assign({},page,{after:cursor});
        return view(null,"page");
    }
    function requestRelations(id,mode,query,direction) {
        if (busy || !snapshot.writable) return false;
        let cursor=0;
        if (direction===0) relationHistory=[];
        else {
            if (!relationPage || relationPage.ident!==id || relationPage.mode!==mode || relationPage.query!==query) return false;
            if (direction>0 && relationNext!==null) {
                cursor=relationNext;relationHistory=relationHistory.concat([relationPage.after]);
            } else if (direction<0 && relationHistory.length) {
                cursor=relationHistory[relationHistory.length-1];relationHistory=relationHistory.slice(0,-1);
            } else return false;
        }
        relationPage={ident:id,mode:mode,query:query,after:cursor};
        relationItems=[];relationNext=null;relationRevision++;
        if (direction===0) relationLifecycle={phase:"running",progress:-1,request:++repeatSequence};
        else relationLifecycle={phase:"idle",progress:-1,request:relationLifecycle.request};
        phase="relations";
        if (!bridge.request(fixturePath,"editorRelationships",relationPage)) {fail("RELATION_READ_NOT_STARTED");return false;}
        return true;
    }
    function relations(id,mode,query) {
        return relationPage && relationPage.ident===id && relationPage.mode===mode && relationPage.query===query?relationItems:[];
    }
    function mutate(operation,args) {
        if (busy || !snapshot.writable || bridge.writeLocked || readbackLocked) return false;
        intent={operation:operation,args:args};
        phase="write";
        lastRejection="";
        invalidateRelations();
        publish("saving",null,"");
        if (!bridge.request(fixturePath,operation,args)) {
            fail("WRITE_NOT_STARTED");
            // snapshot error already reported; UI must retain the draft.
            return false;
        }
        return true;
    }
    function createNote(title,body) {return createNoteInFolder(title,body,null);}
    function createNoteInFolder(title,body,folderId) {
        if (snapshot.total>=10000) { lastRejection="EDITOR_CATALOG_LIMIT"; return false; }
        return mutate("create",{title:title,body:body,folder:folderId,now:Date.now()});
    }
    function saveNote(id,revision,title,body) {return mutate("edit",{ident:id,revision:revision,title:title,body:body,now:Date.now()});}
    function moveNote(id,revision,folder) {return mutate("move",{ident:id,revision:revision,folder:folder,now:Date.now()});}
    function saveNoteMetadata(id,revision,tags,favorite) {return mutate("metadata",{ident:id,revision:revision,tags:tags,favorite:favorite,now:Date.now()});}
    function saveNoteLinks(id,revision,links) {return mutate("links",{ident:id,revision:revision,links:links,now:Date.now()});}
    function deleteNote(id,revision,confirmed) {return mutate("delete",{ident:id,revision:revision,confirmed:confirmed});}
    function createFolder(parent,name) {return mutate("createFolder",{parent:parent,name:name});}
    function renameFolder(id,revision,name) {return mutate("renameFolder",{ident:id,revision:revision,name:name});}
    function deleteFolder(id,revision,confirmed) {return mutate("deleteFolder",{ident:id,revision:revision,confirmed:confirmed});}
    function validView(v) {
        return !!v && Array.isArray(v.items) && v.items.length<=50 && Number.isSafeInteger(v.total) && v.total>=v.items.length && v.total<=10000 &&
            (v.nextAfter===null || (Number.isSafeInteger(v.nextAfter) && v.nextAfter>page.after)) && Array.isArray(v.folders) && v.folders.length<=100
            && v.items.every(function(n){return n && typeof n.id==="string" && typeof n.title==="string" &&
                typeof n.revision==="number" && Array.isArray(n.tags) && Array.isArray(n.links) && !("body" in n);});
    }
    function verified(v,i) {
        if (!validView(v) || !i || !i.receipt) return false;
        const a=i.args, r=i.receipt, d=v.detail, op=i.operation;
        if (a.ident && r.id!==a.ident) return false;
        if (op==="delete") return r.deleted===true && v.detailId===r.id && v.detail===null;
        if (op==="deleteFolder") return r.deleted===true && !v.folders.some(function(n){return n.id===r.id;});
        if (op==="createFolder" || op==="renameFolder") {
            const folder=v.folders.find(function(n){return n.id===r.id;});
            return !!folder && folder.revision===r.revision && folder.name===a.name &&
                (op!=="createFolder" || folder.parentId===a.parent);
        }
        if (v.detailId!==r.id || !d || d.id!==r.id || d.revision!==r.revision || (a.revision!==undefined && r.revision!==a.revision+1)) return false;
        if (op==="create" || op==="edit") return d.title===a.title && d.body===a.body &&
            (op!=="create" || d.folderId===a.folder);
        if (op==="move") return d.folderId===a.folder;
        if (op==="metadata") return d.favorite===a.favorite && JSON.stringify(d.tags)===JSON.stringify(a.tags);
        if (op==="links") return JSON.stringify(d.links)===JSON.stringify(a.links);
        return false;
    }
    function complete(status,result,error) {
        if (phase==="write") {
            if (status!=="FIXTURE_COMMITTED" || !result) { fail(error||status);return; }
            intent={operation:intent.operation,args:intent.args,receipt:result};
            const note= result.id.charAt(0)==="n";
            // Folder deletion can invalidate the current scope; return to root.
            if (intent.operation==="deleteFolder" && page.folder===result.id) {
                const oldFolder=snapshot.folders.find(function(f){return f.id===result.id;});
                page={folder:oldFolder?oldFolder.parentId:null,mode:"folder",query:"",favorites:false,after:0};pageHistory=[];
            }
            view(note?result.id:null,"readback");
            return;
        }
        if (status!=="READY") {fail(error||status);return;}
        if (phase==="relations") {
            if (!result || !Array.isArray(result.items) || result.items.length>50 ||
                (result.nextAfter!==null && (!Number.isSafeInteger(result.nextAfter)||result.nextAfter<=relationPage.after))) {
                fail("INVALID_RELATION_PAGE");return;
            }
            relationItems=result.items;relationNext=result.nextAfter;
            finishRead(phase,"success");
            phase="";relationRevision++;return;
        }
        if (!validView(result)) {fail("INVALID_EDITOR_VIEW");return;}
        if (phase==="readback" && !verified(result,intent)) {fail("COMMIT_READBACK_MISMATCH");return;}
        if (phase==="detail" && (result.detailId!==readId || !result.detail || result.detail.id!==readId)) {fail("NOTE_NOT_AVAILABLE");return;}
        const wasDetail=phase==="detail", id=readId;
        const completedPhase=phase;
        cachedDetail=result.detail;
        nextAfter=result.nextAfter;
        phase="";intent=null;readId="";
        publish(result.total?"ready":"empty",result,"");
        finishRead(completedPhase,"success");
        searchRevision++;
        if (wasDetail) detailReady(id,cachedDetail);
    }

    NotesRecordBridgeFixture {
        id: bridge
        onCompleted: {
            const s=status, r=result, e=errorCode;
            // Do not launch a new child while still in the old callback stack.
            Qt.callLater(function(){adapter.complete(s,r,e);});
        }
    }
}
