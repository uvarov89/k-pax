"""Fixed exact-backup relay transaction. Imported only by trusted panel route_ops."""
import hashlib
import json
import re

# Select only the already-proven service entry; never print credentials in Actions.
READ_ENTRY=r"""
import hashlib,json
from pathlib import Path
b=Path('/etc/sing-box/config.json').read_bytes()
assert hashlib.sha256(b).hexdigest()==payload['config_hash']
c=json.loads(b)
i=[x for x in c['inbounds'] if x.get('type')=='vless' and x.get('listen_port')==443 and (x.get('tls') or {}).get('reality',{}).get('enabled')]
assert len(i)==1
u=[x for x in i[0]['users'] if hashlib.sha256(str(x.get('uuid')).encode()).hexdigest()==payload['uuid_hash']]
assert len(u)==1
assert set(u[0]) <= {'uuid','name','flow'}
print(json.dumps(u[0]))
"""
# The rollback script is generated from this fixed code and stored root-only
# alongside the exact backup. The timer is armed BEFORE installing the change.
TX_BASE=r"""
import fcntl, hashlib, json, os, subprocess, tempfile, secrets
from pathlib import Path
os.umask(0o077)
P=Path('/etc/sing-box/config.json')
B=Path('/var/backups/k-pax-ci')
LOCK='/var/lock/k-pax-singbox.lock'
def sha(b): return hashlib.sha256(b).hexdigest()
def run(args):
    return subprocess.run(args,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,timeout=60).returncode==0
def install(b):
    st=P.stat()
    fd,tmp=tempfile.mkstemp(prefix='.kpax-route-',suffix='.json',dir=P.parent)
    try:
        with os.fdopen(fd,'wb') as f:
            f.write(b); f.flush(); os.fsync(f.fileno())
        os.chown(tmp,st.st_uid,st.st_gid); os.chmod(tmp,st.st_mode & 0o777)
        os.replace(tmp,P)
    finally:
        if os.path.exists(tmp): os.unlink(tmp)
def restart():
    return run(['systemctl','restart','sing-box']) and run(['systemctl','is-active','--quiet','sing-box'])
def restore(d):
    if (d/'committed').exists(): raise RuntimeError('already committed')
    m=json.loads((d/'meta').read_text())
    current=sha(P.read_bytes())
    if current==m['before']:
        if (d/'restored').exists(): return
        if not restart(): raise RuntimeError('rollback restart failed')
        (d/'restored').touch()
        return
    if current!=m['after']: raise RuntimeError('concurrent config change; no overwrite')
    install((d/'backup').read_bytes())
    if not restart(): raise RuntimeError('rollback restart failed')
    (d/'restored').touch()
"""
TX_ACTION=r"""
with open(LOCK,'a') as lock:
    fcntl.flock(lock,fcntl.LOCK_EX)
    if payload['action']=='apply':
        before=P.read_bytes()
        if sha(before)!=payload['before']: raise RuntimeError('stale plan')
        cfg=json.loads(before)
        i=[x for x in cfg['inbounds'] if x.get('type')=='vless' and x.get('listen_port')==443 and (x.get('tls') or {}).get('reality',{}).get('enabled')]
        if len(i)!=1: raise RuntimeError('ambiguous inbound')
        users=i[0]['users']; entry=payload['entry']
        if any(u.get('uuid')==entry['uuid'] or u.get('name')==entry['name'] for u in users): raise RuntimeError('conflict')
        users.append(entry)
        after=(json.dumps(cfg,indent=2)+'\n').encode()
        fd,tmp=tempfile.mkstemp(prefix='.kpax-check-',suffix='.json',dir=P.parent)
        try:
            with os.fdopen(fd,'wb') as f: f.write(after)
            if not run(['sing-box','check','-c',tmp]): raise RuntimeError('validation failed')
        finally: os.unlink(tmp)
        token=secrets.token_hex(12); d=B/('route-repair-'+token)
        d.mkdir(mode=0o700,parents=True)
        (d/'backup').write_bytes(before)
        (d/'meta').write_text(json.dumps({'before':sha(before),'after':sha(after)}))
        (d/'rollback.py').write_text(TX_SOURCE+'\nwith open(LOCK,"a") as lock:\n    fcntl.flock(lock,fcntl.LOCK_EX)\n    restore(Path(__file__).parent)\n')
        if not run(['systemd-run','--unit=kpax-route-'+token,'--on-active=10min','--timer-property=AccuracySec=1s','/usr/bin/python3',str(d/'rollback.py')]): raise RuntimeError('timer failed')
        try:
            install(after)
            if not restart(): raise RuntimeError('restart failed')
        except Exception:
            restore(d); raise
        print(json.dumps({'token':token}))
    else:
        token=payload['token']
        if len(token)!=24 or any(c not in '0123456789abcdef' for c in token): raise RuntimeError('invalid token')
        d=B/('route-repair-'+token)
        if payload['action']=='commit':
            m=json.loads((d/'meta').read_text())
            if sha(P.read_bytes())!=m['after'] or (d/'restored').exists(): raise RuntimeError('not live')
            (d/'committed').touch()
        elif payload['action']=='rollback':
            restore(d)
        else: raise RuntimeError('invalid action')
        # The committed marker is checked under the lock even if stopping fails.
        run(['systemctl','stop','kpax-route-'+token+'.timer'])
        print(json.dumps({'ok':True}))
"""
def remote_tx(remote,target,payload):
    return remote(target,"payload="+repr(payload)+"\nTX_SOURCE="+repr(TX_BASE)+"\n"+TX_BASE+TX_ACTION)

def apply(remote,probe_target,snapshot,target,source,uid_hash,expected_digest,digest,before,e):
    if not re.fullmatch(r"[a-f0-9]{64}",expected_digest) or digest!=expected_digest:
        raise ValueError("stale or missing plan digest; rerun route-plan")
    entry=remote(source,"payload="+repr({"config_hash":snapshot[source]["hash"],"uuid_hash":uid_hash})+"\n"+READ_ENTRY)
    uid=entry.get("uuid",""); name=entry.get("name","")
    if not isinstance(uid,str) or not re.fullmatch(r"[0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}",uid):
        raise ValueError("invalid service identity")
    # Integrity: uuid must match planned hash. Name must be non-empty.
    # Do not refuse solely on kp-* prefix — panel-customer gate is in recovery_plan.
    if hashlib.sha256(uid.encode()).hexdigest()!=uid_hash or not isinstance(name,str) or not name:
        raise ValueError("source identity changed")
    token=remote_tx(remote,target,{"action":"apply","before":snapshot[target]["hash"],"entry":entry}).get("token","")
    if not re.fullmatch(r"[a-f0-9]{24}",token):
        raise RuntimeError("transaction response invalid; rollback timer retained")
    try:
        after=probe_target(target,e)
        improved=any(not before[k] and after[k] for k in ("ru","ru2"))
        preserved=all(after[k] for k in before if before[k])
        if not (after["direct"] and improved and preserved):
            remote_tx(remote,target,{"action":"rollback","token":token})
            print("REPAIR_ROLLED_BACK",flush=True)
            return 1
        remote_tx(remote,target,{"action":"commit","token":token})
        print("REPAIR_COMMITTED "+("ALL_PATHS_OK" if all(after.values()) else "DEGRADED"),flush=True)
        return 0 if all(after.values()) else 1
    except Exception:
        # A failed or lost response is not a successful repair. Local timer remains
        # unless committed marker was actually written; do not claim outcome.
        try: remote_tx(remote,target,{"action":"rollback","token":token})
        except Exception: print("ROLLBACK_UNCONFIRMED check local transaction",flush=True)
        raise
