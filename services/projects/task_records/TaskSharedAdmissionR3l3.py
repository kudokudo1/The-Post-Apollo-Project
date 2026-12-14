"""Disposable shared mutation admission. No production mount or path selection."""
from pathlib import Path
from .clock import mutation_time
from .TaskHierarchySqliteR3c2 import read,check
from .TaskLifecycleSqliteR3c2c import mutate
from .TaskProjectDirectHostR3i import DirectHost
from .TaskProjectLifecycleR3l5 import mutate_project
from .TaskNotesImportR3l6 import import_notes
from .TaskSharedRecoveryR3l8 import preview,recover_shared

# Match the already-inventoried M12q route names. Only operations backed by
# the hierarchy transaction implementation are admitted in this increment.
ROUTES={"HUB":{"addTask","renameTask","setTaskDone","removeTask"},
        "PLANNER":{"addTask","updateTaskDetails"},
        "DETAILS":{"updateTaskDetails"},
        "NOTES":{"importNoteTasks"},
        "RECOVERY":{"undoShared","redoShared"},
        "PROJECTS":{"createProject","renameProject","deleteProject","assignTaskProject",
                    "transferSubtree","deleteProjectToProject"}}
SHAPES={"addTask":{"title"},"renameTask":{"id","title"},
        "setTaskDone":{"id","done"},"removeTask":{"id","confirmed"},
        "updateTaskDetails":{"id","priority","description","dueDate"},
        "importNoteTasks":{"batch"},
        "undoShared":{"confirmed","targetDigest"},"redoShared":{"confirmed","targetDigest"},
        "createProject":{"name"},"renameProject":{"id","name"},
        "deleteProject":{"id","confirmed"},"assignTaskProject":{"taskId","projectId"},
        "transferSubtree":{"id","projectId"},"deleteProjectToProject":{"id","projectId","confirmed"}}

class _CommandAdmission:
    """Internal common routes; entry adapters own path and writer authority."""
    def __init__(self,file,*,clock=None):
        self.file=file
        self.clock=clock

    def _notes(self,revision,digest,batch,now):
        return import_notes(self.file,revision,digest,batch,now)

    def _recover(self,revision,digest,method,target,confirmed):
        return recover_shared(self.file,revision,digest,method,target,confirmed)

    def _review(self,revision,digest,method):
        return preview(self.file,revision,digest,method)

    def baseline(self,revision,digest):
        current=read(self.file)
        s=current["state"]
        check(type(revision) is int and revision==s["revision"] and digest==current["digest"],"STALE_BASELINE")
        model=s["model"]
        check(all(p["family"]=="normal" and not p["fields"] for p in model["projects"])
              and not model["operations"]
              and all(not t["values"] and t["remote"] is None for t in model["tasks"]),
              "UNREPRESENTABLE_SHARED_MODEL")
        return current

    def submit(self,surface,method,revision,digest,args):
        check(type(surface) is str and type(method) is str
              and method in ROUTES.get(surface,set()),"UNSUPPORTED_ROUTE")
        check(type(args) is dict and set(args)==SHAPES[method],"INVALID_ARGUMENTS")
        current=self.baseline(revision,digest)
        s=current["state"]
        now=mutation_time(s,self.clock)
        if surface=="NOTES":
            return self._notes(revision,digest,args["batch"],now)
        if surface=="RECOVERY":
            return self._recover(revision,digest,method,args["targetDigest"],args["confirmed"])
        if surface=="PROJECTS":
            return mutate_project(self.file,revision,digest,method,args,now)
        if method=="addTask":
            # Existing addTask creates an unassigned root, not a project child.
            unassigned={t["id"] for t in s["model"]["tasks"] if t["projectId"] is None}
            unassigned.update(b["id"] for b in s["buckets"] if b["projectId"] is None)
            position=sum(p["id"] in unassigned and p["parentId"] is None for p in s["placements"])
            q={"action":"create","projectId":None,"parentId":None,"position":position,
               "title":args["title"],"nowMs":now,"confirmFirstChild":False}
        elif method=="renameTask":
            q={"action":"renameTask","id":args["id"],"title":args["title"],"nowMs":now}
        elif method=="setTaskDone":
            q={"action":"complete","id":args["id"],"done":args["done"],"nowMs":now}
        elif method=="updateTaskDetails":
            q={"action":"updateDetails","id":args["id"],"priority":args["priority"],
               "description":args["description"],"dueDate":args["dueDate"],"nowMs":now}
        else:
            q={"action":"delete","id":args["id"],"confirmed":args["confirmed"],"nowMs":now}
        # The actual transaction rechecks revision/digest under BEGIN IMMEDIATE.
        # Record all accepted writes in the existing history, never another DB.
        return mutate(self.file,revision,digest,q,record_history=True)

    def recovery_preview(self,revision,digest,method):
        self.baseline(revision,digest)
        return self._review(revision,digest,method)

    def project_edit(self,project_id,revision,digest,command):
        self.baseline(revision,digest)
        return DirectHost(self.file,project_id,clock=self.clock).execute(revision,digest,command)


class SharedAdmission(_CommandAdmission):
    def __init__(self,file,*,clock=None):
        check(isinstance(file,Path) and file.is_absolute()
              and file.parent.name.startswith("tasks-r3l3-")
              and file.parent.resolve()==file.parent,"FIXTURE_ONLY")
        check((file.parent/"R3L3_TEST_ONLY").read_bytes()==b"R3L3_SYNTHETIC_ONLY\n","FIXTURE_ONLY")
        super().__init__(file,clock=clock)
