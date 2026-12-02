#!/usr/bin/env python3
"""Read-only route audit and guarded recovery plan. Runs on trusted panel."""
import argparse
import contextlib
import hashlib
import io
import json
import re
import sqlite3
import subprocess
import sys
from pathlib import Path
from diagnose_node import softprobe_one
from route_repair import apply as apply_repair

FRONTS={"ru":"195.133.45.167","ru2":"152.228.112.142"}
EXITS={"de":("31.77.116.51",2443),"fi":("144.31.169.6",2444),"pl":("2.26.225.213",2445),"bg":("79.124.7.111",2446)}
HOSTS={**FRONTS,**{k:v[0] for k,v in EXITS.items()}}
# Secrets remain in remote root processes or panel process memory; never print.
# Export only hashes and equality-relevant fields, not full configuration.
SNAP=r"""
import hashlib,json
from pathlib import Path
def h(v): return hashlib.sha256(str(v).encode()).hexdigest() if v else ''
b=Path('/etc/sing-box/config.json').read_bytes(); c=json.loads(b)
ins=[]; outs=[]
for i in c.get('inbounds',[]):
    if i.get('type')!='vless': continue
    tls=i.get('tls') or {}; real=tls.get('reality') or {}
    ins.append({'port':i.get('listen_port'),'tag':i.get('tag'),
        'reality':bool(real.get('enabled')),'sid':real.get('short_id'),
        'sni':tls.get('server_name'),'key_hash':h(real.get('private_key')),
        'users':[{'uuid_hash':h(u.get('uuid')),'name_hash':h(u.get('name')),
                  'customer_name':str(u.get('name','')).lower().startswith('kp-'),
                  'named':bool(u.get('name')),'flow':u.get('flow') or ''}
                 for u in i.get('users',[])]})
for o in c.get('outbounds',[]):
    if o.get('type')!='vless' or not str(o.get('tag','')).startswith('to-'): continue
    tls=o.get('tls') or {}; real=tls.get('reality') or {}
    outs.append({'tag':o.get('tag'),'uuid_hash':h(o.get('uuid')),
         'flow':o.get('flow') or '','server':o.get('server'),
         'port':o.get('server_port'),'sni':tls.get('server_name'),
         'sid':real.get('short_id'),'key_hash':h(real.get('public_key'))})
print(json.dumps({'hash':hashlib.sha256(b).hexdigest(),'inbounds':ins,'outbounds':outs}))
"""
def remote(node,code):
    if node not in HOSTS: raise ValueError("unknown node")
    cfg=json.loads(Path("/etc/k-pax/config.json").read_text())
    p=subprocess.run(["ssh","-i",cfg["ssh_key"],"-o","BatchMode=yes",
       "-o","StrictHostKeyChecking=yes","-o","ConnectTimeout=12",
       "-o","UserKnownHostsFile="+(cfg.get("known_hosts") or "/etc/k-pax/known_hosts"),
       "root@"+HOSTS[node],"python3","-"],input=code,text=True,
       capture_output=True,timeout=90)
    if p.returncode: raise RuntimeError("remote failure")
    return json.loads(p.stdout)

def one(items,predicate):
    matches=[v for v in items if predicate(v)]
    if len(matches)!=1: raise ValueError("ambiguous config entry")
    return matches[0]

def inbound(s,port):
    return one(s["inbounds"],lambda i:i["port"]==port and i["reality"])

def outbound(s,target):
    return one(s["outbounds"],lambda o:o["tag"]=="to-"+target)

def matches(o,i):
    return any(o["uuid_hash"] and u["uuid_hash"]==o["uuid_hash"] and u["flow"]==o["flow"] for u in i["users"])

def recovery_plan(snap,target,customers):
    dst=inbound(snap[target],443)
    outs=[outbound(snap[f],target) for f in FRONTS]
    uid,flow=outs[0]["uuid_hash"],outs[0]["flow"]
    if not re.fullmatch(r"[a-f0-9]{64}",uid): raise ValueError("missing identity")
    if any((o["uuid_hash"],o["flow"])!=(uid,flow) for o in outs):
        raise ValueError("front identity disagreement")
    if uid in customers: raise ValueError("panel customer identity; use approved user sync")
    if any(u["uuid_hash"]==uid for u in dst["users"]): raise ValueError("identity already present; investigate transport")
    sources=[]
    for sibling in EXITS:
        if sibling==target: continue
        if any((outbound(snap[f],sibling)["uuid_hash"],outbound(snap[f],sibling)["flow"])!=(uid,flow) for f in FRONTS): continue
        users=[u for u in inbound(snap[sibling],443)["users"] if (u["uuid_hash"],u["flow"])==(uid,flow)]
        # Accept named users already proven absent from panel customers (uid check above).
        # Historical service accounts may use a kp-* name prefix without being billed users.
        if len(users)==1 and users[0]["named"]:
            sources.append((sibling,users[0]))
    if not sources: raise ValueError("no proven shared non-customer service identity")
    source,entry=sources[0]
    if any(u!=entry for _,u in sources): raise ValueError("source identities disagree")
    if any(u["name_hash"]==entry["name_hash"] for u in dst["users"]):
        raise ValueError("existing name conflicts")
    digest=hashlib.sha256(json.dumps({"target":target,"source":source,"entry":entry,
       "hashes":{k:v["hash"] for k,v in snap.items()}},sort_keys=True).encode()).hexdigest()
    return source,digest

def load_env():
    return {k.strip():v.strip().strip('"') for l in Path("/etc/k-pax/ci-e2e.env").read_text().splitlines()
         if "=" in l and not l.lstrip().startswith("#") for k,v in [l.split("=",1)]}

def probe(label,host,port,sni,pbk,sid,uid,expected,requested_target):
    # Labels must encode the requested exit; mismatch is a hard FAIL (no silent
    # acceptance of a parallel/other-country run).
    if f"-{requested_target}" not in label and not label.startswith(
            f"direct-{requested_target}"):
        print("PROBE",label,"FAIL label/target mismatch want="+requested_target,flush=True)
        return False
    with contextlib.redirect_stdout(io.StringIO()):
        status,detail=softprobe_one(label,host,port,sni,pbk,sid,uid,expected)
    ok=status=="OK" and detail in ("HTTP 204 egress="+expected,"HTTP 200 egress="+expected)
    if ok and expected and f"egress={expected}" not in detail:
        ok=False
    print("PROBE",label,"OK" if ok else "FAIL",detail if not ok else "",flush=True)
    return ok

def test_target(t,e):
    ip,port=EXITS[t]; pre="E2E_"+t.upper()+"_"; uid=e["E2E_UUID"]
    print("REQUESTED_TARGET="+t,flush=True)
    print("EXPECTED_EGRESS_IP="+ip,flush=True)
    results={"direct":probe("direct-"+t,ip,443,e[pre+"SNI"],e[pre+"PBK"],e[pre+"SID"],uid,ip,t)}
    for f,addr in FRONTS.items():
        results[f]=probe(f+"-"+t,addr,port,e["E2E_FRONT_SNI"],e["E2E_FRONT_PBK"],e["E2E_FRONT_SID"],uid,ip,t)
    # Cancelled / empty result sets must never count as success.
    if not results or any(v is None for v in results.values()):
        raise ValueError("incomplete probe matrix")
    return results

def main():
    p=argparse.ArgumentParser(); p.add_argument("action",choices=["audit","plan","apply"])
    p.add_argument("target",choices=list(EXITS)); p.add_argument("digest",nargs="?",default=""); a=p.parse_args()
    e=load_env()
    print("ROUTE_OPS action="+a.action+" target="+a.target,flush=True)
    nodes=list(FRONTS)+([a.target] if a.action=="audit" else list(EXITS))
    s={k:remote(k,SNAP) for k in nodes}; dest=inbound(s[a.target],443)
    for f in FRONTS:
        o=outbound(s[f],a.target)
        i=inbound(s[f],EXITS[a.target][1])
        print("AUTH",f+"-"+a.target,"OK" if matches(o,dest) else "MISMATCH",flush=True)
        print("FRONT_TEST_USER",f,"PRESENT" if any(u["uuid_hash"]==hashlib.sha256(e["E2E_UUID"].encode()).hexdigest() for u in i["users"]) else "MISSING",flush=True)
    before=test_target(a.target,e)
    if a.action=="audit": return 0 if all(before.values()) else 1
    if not before["direct"] or all(before.values()): raise ValueError("direct must work and a front must fail")
    with sqlite3.connect("file:/var/lib/k-pax/k-pax.db?mode=ro",uri=True) as db:
        customers={hashlib.sha256(str(x[0]).encode()).hexdigest() for x in db.execute("SELECT uuid FROM users WHERE uuid IS NOT NULL")}
    source,digest=recovery_plan(s,a.target,customers)
    # RU2 has a separate known fault; at least one verified source front must work.
    health=test_target(source,e)
    if not health["direct"] or not any(health[f] for f in FRONTS):
        raise ValueError("source route not verified healthy")
    print("PLAN source="+source+" target="+a.target+" operation=restore_missing_shared_service_user")
    print("PLAN_DIGEST="+digest)
    if a.action=="apply":
        return apply_repair(remote,test_target,s,a.target,source,outbound(s["ru"],a.target)["uuid_hash"],a.digest,digest,before,e)
    print("PLAN_ONLY no production writes")
    return 0

if __name__=="__main__":
    try: rc=main()
    except ValueError as exc: print("REFUSED:",str(exc)); rc=1
    except Exception as exc: print("FAIL",type(exc).__name__); rc=1
    print("STATUS="+("OK" if rc==0 else "FAIL")); sys.exit(rc)
