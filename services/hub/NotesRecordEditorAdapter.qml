import QtQuick
import Quickshell

// Adapter for the actual existing editor, admitted only to N3d synthetic fixtures.
// Compact catalog only; exactly one body cache; never mount in the live shell.
Scope {
    id: adapter
    readonly property bool asyncNotebook: true
    readonly property int maxBodyLength: 65536
    readonly property bool liveWriteReady: false
    property string fixturePath: ""
    property string phase: ""
    property bool readbackLocked: false
    property int searchPages: 0
    readonly property bool busy: phase !== "" || bridge.busy
    property string lastRejection: ""
    property var snapshot: ({state:"loading",writable:false,error:"",items:[],folders:[],total:0})
    property var cachedDetail: null
    property var intent: null
    property string readId: ""
    property string searchTerm: ""
    property bool searchFav: false
    property bool searchConfirmed: false
    property int searchRevision: 0
    property var matched: []
    property int searchCursor: 0
    signal detailReady(string id,var detail)

    function publish(state,view,reason) {
        const previous=snapshot;
        const items=view ? view.items : previous.items;
        const folders=view ? view.folders : previous.folders;
        snapshot={state:state,writable:(state==="ready"||state==="empty")&&!bridge.writeLocked&&!readbackLocked,
            error:reason||"",items:items,folders:folders,total:items.length};
    }
    function fail(reason) {
        const wasRead=phase==="detail", id=readId;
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
        if (!bridge.request(fixturePath,"editorView",{ident:id})) {
            fail("READ_NOT_STARTED"); return false;
        }
        return true;
    }
    function reloadFromDisk() {
        if (busy || fixturePath==="") return false;
        invalidateSearch();
        cachedDetail=null;
        publish("loading",null,"");
        return view(null,"reload");
    }
    function getNote(id) {return cachedDetail && cachedDetail.id===id ? cachedDetail:null;}
    function requestDetail(id) {
        if (busy || !snapshot.writable || !snapshot.items.some(function(n){return n.id===id;})) return false;
        readId=id;
        return view(id,"detail");
    }
    function invalidateSearch() {
        searchConfirmed=false; matched=[]; searchRevision++;
    }
    function searchMatches(query,fav) {
        return searchConfirmed && searchTerm===query && searchFav===fav;
    }
    function cachedSearch(query,fav) {
        if (!searchMatches(query,fav)) return [];
        return snapshot.items.filter(function(n){return matched.indexOf(n.id)>=0;});
    }
    function searchNotes(query) {return cachedSearch(query,false);}
    function searchFavorites(query) {return cachedSearch(query,true);}
    function requestSearch(query,fav) {
        if (busy || !snapshot.writable || typeof query!=="string" || query.length>160) return false;
        invalidateSearch();
        searchTerm=query;searchFav=fav;searchCursor=0;searchPages=0;
        return searchPage();
    }
    function searchPage() {
        phase="search";
        if (++searchPages>8) {fail("SEARCH_PAGE_LIMIT");return false;}
        if (!bridge.request(fixturePath,"search",{query:searchTerm,after:searchCursor,limit:100,favorites:searchFav})) {
            fail("SEARCH_NOT_STARTED"); return false;
        }
        return true;
    }
    function mutate(operation,args) {
        if (busy || !snapshot.writable || bridge.writeLocked || readbackLocked) return false;
        intent={operation:operation,args:args};
        phase="write";
        lastRejection="";
        invalidateSearch();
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
        if (snapshot.total>=100) { lastRejection="EDITOR_CATALOG_LIMIT"; return false; }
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
        return !!v && Array.isArray(v.items) && v.items.length<=100 && Array.isArray(v.folders) && v.folders.length<=100
            && v.items.every(function(n){return n && typeof n.id==="string" && typeof n.title==="string" &&
                typeof n.revision==="number" && Array.isArray(n.tags) && Array.isArray(n.links) && !("body" in n);});
    }
    function verified(v,i) {
        if (!validView(v) || !i || !i.receipt) return false;
        const a=i.args, r=i.receipt, d=v.detail, op=i.operation;
        if (a.ident && r.id!==a.ident) return false;
        if (op==="delete") return r.deleted===true && !v.items.some(function(n){return n.id===r.id;});
        if (op==="deleteFolder") return r.deleted===true && !v.folders.some(function(n){return n.id===r.id;});
        if (op==="createFolder" || op==="renameFolder") {
            const folder=v.folders.find(function(n){return n.id===r.id;});
            return !!folder && folder.revision===r.revision && folder.name===a.name &&
                (op!=="createFolder" || folder.parentId===a.parent);
        }
        if (!d || d.id!==r.id || d.revision!==r.revision || (a.revision!==undefined && r.revision!==a.revision+1)) return false;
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
            const note= result.id.charAt(0)==="n" && result.deleted!==true;
            view(note?result.id:null,"readback");
            return;
        }
        if (status!=="READY") {fail(error||status);return;}
        if (phase==="search") {
            if (!result || !Array.isArray(result.items) || result.items.length>100) {fail("INVALID_SEARCH_RESULT");return;}
            matched=matched.concat(result.items.map(function(n){return n.id;}));
            if (matched.length>100) {fail("EDITOR_CATALOG_LIMIT");return;}
            if (result.nextAfter!==null) {
                if (!Number.isSafeInteger(result.nextAfter) || result.nextAfter<=searchCursor) {fail("INVALID_SEARCH_CURSOR");return;}
                searchCursor=result.nextAfter;
                // Bounded candidate catalog (100 rows, 16 scanned per short page).
                searchPage();return;
            }
            phase="";searchConfirmed=true;searchRevision++;return;
        }
        if (!validView(result)) {fail("INVALID_EDITOR_VIEW");return;}
        if (phase==="readback" && !verified(result,intent)) {fail("COMMIT_READBACK_MISMATCH");return;}
        if (phase==="detail" && (!result.detail || result.detail.id!==readId)) {fail("NOTE_NOT_AVAILABLE");return;}
        const wasDetail=phase==="detail", id=readId;
        cachedDetail=result.detail;
        phase="";intent=null;readId="";
        publish(result.items.length?"ready":"empty",result,"");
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
