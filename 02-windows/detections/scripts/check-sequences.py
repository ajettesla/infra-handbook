"""Run offline, invented event chains. No system queries or SIEM access."""
from copy import deepcopy

# t is UTC seconds since start. IDs, names, hashes and addresses are fictional.
CASES = {
    "account": [
        dict(t=0, id=4720, host="DC01", new_sid="user-A"),
        dict(t=15, id=4728, host="DC02", member_sid="user-A", group_sid="pilot-group"),
        dict(t=35, id=4624, host="FS01", user_sid="user-A", session="0x71"),
        dict(t=36, id=4672, host="FS01", user_sid="user-A", session="0x71"),
        dict(t=72, id=4688, host="FS01", user_sid="user-A", session="0x71")
    ],
    "remote": [
        dict(t=0, id=4624, host="FS01", kind=3, session="0x4a", user_sid="user-B"),
        dict(t=5, id=5140, host="FS01", session="0x4a", user_sid="user-B"),
        dict(t=16, id=7045, host="FS01", image="ExampleSvc.exe"),
        dict(t=28, id=1, host="FS01", image="ExampleSvc.exe", guid="proc-2"),
        dict(t=32, id=3, host="FS01", guid="proc-2")
    ],
    "certificate": [
        dict(t=0, id=5136, host="DC01", template="test-template"),
        dict(t=65, id=4886, host="CA01", request="8", template="test-template"),
        dict(t=101, id=4887, host="CA01", request="8", issuer="lab-ca", serial="0081", owner="user-C"),
        dict(t=192, id=4768, host="DC02", result="success", issuer="lab-ca", serial="0081", owner="user-C")
    ],
}
# Normalized IDs are already scoped by channel and provider in the fixture contract.
SIGNATURES = {"account":[4720,4728,4624,4672,4688],
              "remote":[4624,5140,7045,1,3],
              "certificate":[5136,4886,4887,4768]}

def same(*values):
    return all(value not in (None, "", "-", "0x0") for value in values) and len(set(values)) == 1

def classify(kind, events, seconds=600):
    """Validate one proposed chain, not a stream of unrelated events."""
    if kind not in SIGNATURES or [e.get("id") for e in events] != SIGNATURES[kind]:
        return "no match"
    if any(not e.get("host") or not isinstance(e.get("t"), int) for e in events):
        return "no match"
    if any(a["t"] > b["t"] for a,b in zip(events,events[1:])) or events[-1]["t"]-events[0]["t"] > seconds:
        return "no match"
    if kind == "account":
        create,add,login,priv,proc = events
        if (add.get("group_sid") == "pilot-group"
            and same(create.get("new_sid"),add.get("member_sid"),login.get("user_sid"),
                     priv.get("user_sid"),proc.get("user_sid"))
            and same(login["host"],priv["host"],proc["host"])
            and same(login.get("session"),priv.get("session"),proc.get("session"))):
            return "linked events"
    if kind == "remote":
        login,share,service,proc,net = events
        if (login.get("kind")==3 and same(*(e["host"] for e in events))
            and same(login.get("session"),share.get("session"))
            and same(login.get("user_sid"),share.get("user_sid"))
            and same(service.get("image"),proc.get("image"))
            and same(proc.get("guid"),net.get("guid"))):
            return "review only"  # 7045 lacks a reliable link to this user's logon.
    if kind == "certificate":
        change,request,issue,login = events
        if (same(change.get("template"),request.get("template"))
            and same(request["host"],issue["host"]) and same(request.get("request"),issue.get("request"))
            and same(issue.get("issuer"),login.get("issuer")) and same(issue.get("serial"),login.get("serial"))
            and same(issue.get("owner"),login.get("owner")) and login.get("result")=="success"):
            return "linked events"
    return "no match"

def check():
    tests=0
    for kind,case in CASES.items():
        verdict = "review only" if kind=="remote" else "linked events"
        if classify(kind,case)!=verdict:
            raise ValueError(kind+" positive control failed")
        tests+=1
        for index in range(len(case)):
            if classify(kind,case[:index]+case[index+1:])!="no match":
                raise ValueError(f"{kind} passed without stage {index}")
            tests+=1
        changes={"account":[(1,"member_sid","group-SID"),(1,"group_sid","other"),
                            (3,"session","another"),(4,"host","CL02"),(4,"user_sid",None)],
                 "remote":[(0,"kind",10),(1,"session","another"),(2,"host","WEB01"),
                           (3,"image","another.exe"),(4,"guid",None)],
                 "certificate":[(0,"template","other"),(2,"host","CA02"),(2,"request","9"),
                                (3,"serial",None),(3,"issuer","other"),(3,"owner","other"),(3,"result","failed")]}
        for i,k,v in changes[kind]+[(1,"t",-1),(-1,"t",601)]:
            sample=deepcopy(case)
            sample[i][k]=v
            if classify(kind,sample)!="no match":
                raise ValueError(f"{kind} ignored {k}")
            tests+=1
        sample=deepcopy(case)
        sample[-1]["t"]=600
        if classify(kind,sample)!=verdict:
            raise ValueError(kind+" boundary failed")
        tests+=1
        print(kind,verdict)
    print(f"PASS {tests} sequence checks with synthetic events")

if __name__ == "__main__":
    check()

