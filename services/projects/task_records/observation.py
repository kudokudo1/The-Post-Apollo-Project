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


def identity(observation):
    r=observation["result"]
    return {"revision":r["state"]["revision"],"digest":r["digest"],
            "historyDigest":observation["historyDigest"]}

def valid(value):
    return (type(value) is dict and set(value)=={"revision","digest","historyDigest"}
            and type(value["revision"]) is int and value["revision"]>=0
            and all(type(value[k]) is str and len(value[k])==64
                    and all(c in "0123456789abcdef" for c in value[k])
                    for k in ("digest","historyDigest")))

