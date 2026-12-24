"""Offline provisioning tests. All infrastructure commands are replaced by fixtures."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

mock = r'''
import os, json, sys
from pathlib import Path
cmd = Path(sys.argv[0]).name
a = sys.argv[1:]
db = Path(os.environ["DATABASE"])
s = json.loads(db.read_text())
fail = os.environ["FAIL"]
def finish(text="", code=0):
    print(text)
    sys.exit(code)
def change():
    s["writes"].append(cmd+" "+" ".join(a))
    db.write_text(json.dumps(s))
    sys.exit()
def inventory(key):
    finish(json.dumps([s[key]] if key in s else []))
uuid="12345678-1234-1234-1234-123456789012"
if cmd == "hostname": finish("lima-practice")
if cmd == "findmnt":
    finish({"SOURCE":"UUID="+uuid, "FSTYPE":"btrfs","LABEL":"forever-data",
            "UUID":"wrong" if fail=="mount" else uuid}[a[-3]])
if cmd == "flock": finish()
if cmd == "btrfs":
    if a[1]=="create":
        Path(a[2]).mkdir()
        change()
    finish("UUID: sample-id")
if cmd=="ip":
    finish('[{"dst":"10.77.0.0/16","dev":"other"}]' if fail=="overlap" and "route" in a else '[]')
if cmd=="timeout": os.execvp(a[1],a[1:])
if cmd=="sleep": finish()
if cmd!="incus": finish("unknown mock",99)
if a[:2]==["remote","get-default"]: finish("local")
if os.environ.get("INCUS_PROJECT")!="default": finish("Project not pinned",99)
if a[:2]==["image","info"]: finish("",int(fail=="offline"))
if a[0]=="list": inventory("instance")
if a[1]=="list":
    if fail=="inventory": finish("",1)
    inventory(a[0])
if a[1]=="create":
    if fail==a[0]: finish("",1)
    s[a[0]]={"name":a[2],"driver":"btrfs","type":"bridge","managed":True,
             "config":dict(t.split("=",1) for t in a if "=" in t)}
    change()
if a[0]=="init":
    if fail=="init": finish("",1)
    s["instance"]={"name":a[2],"profiles":[],"type":"container","status":"Stopped",
      "config":dict(t.split("=",1) for t in a if "=" in t),
      "devices":{"root":{"pool":a[a.index("--storage")+1],"type":"disk","path":"/"}}}
    change()
c=s["instance"]
if a[:3]==["config","device","add"]:
    if fail=="nic": finish("",1)
    c["devices"][a[4]]=dict(type=a[5],**dict(t.split("=",1) for t in a[6:]))
    change()
if a[:2]==["config","get"]: finish(c["config"].get(a[3],""))
if a[:2]==["config","set"]:
    key,value=a[3].split("=",1)
    if key==fail: finish("",1)
    c["config"][key]=value
    change()
if a[0]=="start":
    if fail=="start": finish("",1)
    c["status"]="Running"
    change()
if a[0]=="exec": finish("2: eth0 inet 10.77.0.10/24")
finish("Unexpected command: "+repr(a),99)
'''
root=Path(__file__).resolve().parents[1]
script=(root/"host/incus.sh").read_text()
with tempfile.TemporaryDirectory() as d:
    tmp=Path(d)
    disk=tmp/"disk"
    disk.mkdir()
    db=tmp/"db"
    db.write_text('{"writes":[]}')
    def read(): return json.loads(db.read_text())
    def save(s): db.write_text(json.dumps(s))
    for tool in "hostname findmnt flock incus btrfs ip timeout sleep".split():
        path=tmp/tool
        path.write_text("#!"+sys.executable+"\n"+mock)
        path.chmod(0o700)
    # Restrict the test PATH to mocks and the small set of read-only utilities.
    import shutil
    for tool in ("date","awk","cat","python3"):
        (tmp/tool).symlink_to(shutil.which(tool))
    text=script.replace('folder=/mnt/forever','folder="'+str(disk)+'"').replace(
        '/run/forever-provision.lock',str(tmp/'lock')).replace('$EUID','0')
    def run(fail='',ok=False,readonly=False):
        before=read()["writes"]
        proc=subprocess.run(["/bin/bash","-s","--","practice"],input=text,
            env=dict(os.environ,PATH=d,DATABASE=str(db),FAIL=fail,TZ="UTC"),
            capture_output=True,text=True,timeout=45)
        assert (proc.returncode==0)==ok,(fail,proc.stderr)
        if readonly: assert read()["writes"]==before,fail
        print("PASS",fail or "resume",proc.stderr.strip().splitlines()[-1],flush=True)
    for fail in ("mount","inventory","overlap","offline"):
        run(fail,readonly=True)
    for failure,key in [("storage",None),("network","storage"),("init","network"),
                        ("nic","instance"),("limits.memory","instance"),("start","instance")]:
        run(failure)
        if key: assert key in read(),failure
    run(ok=True)
    state=read()
    assert state["instance"]["config"]["limits.memory"]=="1GiB"
    assert state["instance"]["config"]["snapshots.schedule"]=="30 20 * * *"
    run("offline",ok=True,readonly=True)
    for name,field,value in [("storage","source","/other"),("network","user.forever","foreign"),
          ("instance","security.privileged","true"),("instance","limits.memory","2GiB")]:
        altered=read()
        altered[name]["config"][field]=value
        save(altered)
        run(field,readonly=True)
        save(state)

    # Start over only in the generated fixture directory.
    (disk/".forever-subvolume").unlink()
    (disk/"incus").rmdir()
    save({"writes":[]})
    run("fresh",ok=True)
    run("repeat",ok=True,readonly=True)
    assert read()["instance"]["status"]=="Running"
