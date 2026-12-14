"""Independent read-only state/history observation; no write admission."""
from .TaskHierarchySqliteR3c2 import connect,load,check,m10l
from .TaskHierarchyHistoryR3i4 import history

def inspect(con):
    current=load(con)
    h=history(con,current["digest"])
    check(con.execute("PRAGMA integrity_check").fetchone()[0]=="ok","INTEGRITY_FAILURE")
    return {"result":current,"history":h,"historyDigest":m10l._hash(h)}

def observe(file):
    con=connect(file)
    try:
        con.execute("BEGIN")
        return inspect(con)
    finally:con.close()

