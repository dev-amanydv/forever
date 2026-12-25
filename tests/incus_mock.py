import json
import os
import sys
from pathlib import Path

DISK_UUID = "12345678-1234-1234-1234-123456789012"

command = Path(sys.argv[0]).name
args = sys.argv[1:]
failure = os.environ["FAIL"]
database = Path(os.environ["DATABASE"])
state = json.loads(database.read_text())


def finish(text="", code=0):
    print(text)
    sys.exit(code)


def fail_if(step):
    if failure == step:
        finish(code=1)


def save_change():
    state["writes"].append(" ".join([command, *args]))
    database.write_text(json.dumps(state))
    sys.exit()


def show(resource):
    finish(json.dumps([state[resource]] if resource in state else []))


def options(words):
    return dict(word.split("=", 1) for word in words if "=" in word)


def findmnt():
    column = args[-3]
    finish({
        "SOURCE": "UUID=" + DISK_UUID,
        "FSTYPE": "btrfs",
        "LABEL": "forever-data",
        "UUID": "wrong" if failure == "mount" else DISK_UUID,
    }[column])


def btrfs():
    if args[1] == "create":
        Path(args[2]).mkdir()
        save_change()
    finish("UUID: sample-id")


def ip():
    if failure == "overlap" and "route" in args:
        finish('[{"dst": "10.77.0.0/16", "dev": "other"}]')
    finish("[]")


def create_resource(kind):
    fail_if(kind)
    state[kind] = {
        "name": args[2],
        "driver": "btrfs",
        "type": "bridge",
        "managed": True,
        "config": options(args),
    }
    save_change()


def create_instance():
    fail_if("init")
    pool = args[args.index("--storage") + 1]
    state["instance"] = {
        "name": args[2],
        "profiles": [],
        "type": "container",
        "status": "Stopped",
        "config": options(args),
        "devices": {"root": {"pool": pool, "type": "disk", "path": "/"}},
    }
    save_change()


def add_device():
    fail_if("nic")
    name, kind = args[4], args[5]
    state["instance"]["devices"][name] = {"type": kind, **options(args[6:])}
    save_change()


def set_config():
    key, value = args[3].split("=", 1)
    fail_if(key)
    state["instance"]["config"][key] = value
    save_change()


def start_instance():
    fail_if("start")
    state["instance"]["status"] = "Running"
    save_change()


def incus():
    if args[:2] == ["remote", "get-default"]:
        finish("local")
    if os.environ.get("INCUS_PROJECT") != "default":
        finish("Project not pinned", 99)
    if args[:2] == ["image", "info"]:
        fail_if("offline")
        finish()
    if args[0] == "list":
        show("instance")
    if args[1] == "list":
        fail_if("inventory")
        show(args[0])
    if args[1] == "create":
        create_resource(args[0])
    if args[0] == "init":
        create_instance()
    if args[:3] == ["config", "device", "add"]:
        add_device()
    if args[:2] == ["config", "get"]:
        finish(state["instance"]["config"].get(args[3], ""))
    if args[:2] == ["config", "set"]:
        set_config()
    if args[0] == "start":
        start_instance()
    if args[0] == "exec":
        finish("2: eth0 inet 10.77.0.10/24")
    finish("Unexpected command: " + repr(args), 99)


def timeout():
    os.execvp(args[1], args[1:])


def hostname():
    finish("lima-practice")


commands = {
    "btrfs": btrfs,
    "findmnt": findmnt,
    "flock": finish,
    "hostname": hostname,
    "incus": incus,
    "ip": ip,
    "sleep": finish,
    "timeout": timeout,
}
commands[command]()
