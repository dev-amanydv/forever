import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

TESTS = Path(__file__).resolve().parent
SCRIPT = (TESTS.parent / "host/incus.sh").read_text()
MOCK = (TESTS / "incus_mock.py").read_text()
MOCKED_TOOLS = ("btrfs", "findmnt", "flock", "hostname", "incus", "ip", "sleep", "timeout")
REAL_TOOLS = ("awk", "cat", "date", "python3")

STOPPED_BEFORE_ANY_CHANGE = ("mount", "inventory", "overlap", "offline")
STOPPED_PARTWAY = (
    ("storage", None),
    ("network", "storage"),
    ("init", "network"),
    ("nic", "instance"),
    ("limits.memory", "instance"),
    ("start", "instance"),
)
CHANGED_BY_SOMEONE_ELSE = (
    ("storage", "source", "/other"),
    ("network", "user.forever", "foreign"),
    ("instance", "security.privileged", "true"),
    ("instance", "limits.memory", "2GiB"),
)


class Sandbox:
    def __init__(self, folder):
        self.folder = folder
        self.disk = folder / "disk"
        self.database = folder / "database"
        self.disk.mkdir()
        self.save({"writes": []})
        self.install_tools()
        self.script = self.redirect_paths(SCRIPT)

    def install_tools(self):
        for tool in MOCKED_TOOLS:
            path = self.folder / tool
            path.write_text(f"#!{sys.executable}\n{MOCK}")
            path.chmod(0o700)
        for tool in REAL_TOOLS:
            (self.folder / tool).symlink_to(shutil.which(tool))

    def redirect_paths(self, script):
        replacements = {
            "folder=/mnt/forever": f'folder="{self.disk}"',
            "/run/forever-provision.lock": str(self.folder / "lock"),
            "$EUID": "0",
        }
        for old, new in replacements.items():
            assert old in script, old
            script = script.replace(old, new)
        return script

    def read(self):
        return json.loads(self.database.read_text())

    def save(self, state):
        self.database.write_text(json.dumps(state))

    def empty(self):
        (self.disk / ".forever-subvolume").unlink()
        (self.disk / "incus").rmdir()
        self.save({"writes": []})

    def run(self, name, failure="", succeeds=False, changes_nothing=False):
        writes_before = self.read()["writes"]
        environment = dict(
            os.environ,
            PATH=str(self.folder),
            DATABASE=str(self.database),
            FAIL=failure,
            TZ="UTC",
        )
        result = subprocess.run(
            ["/bin/bash", "-s", "--", "practice"],
            input=self.script,
            env=environment,
            capture_output=True,
            text=True,
            timeout=45,
        )
        assert (result.returncode == 0) == succeeds, (name, result.stderr)
        if changes_nothing:
            assert self.read()["writes"] == writes_before, name
        print("PASS", name, result.stderr.strip().splitlines()[-1], flush=True)


def test_early_failures(sandbox):
    for failure in STOPPED_BEFORE_ANY_CHANGE:
        sandbox.run(failure, failure=failure, changes_nothing=True)


def test_resume_after_each_failure(sandbox):
    for failure, created in STOPPED_PARTWAY:
        sandbox.run(failure, failure=failure)
        assert created is None or created in sandbox.read(), failure
    sandbox.run("resume", succeeds=True)

    config = sandbox.read()["instance"]["config"]
    assert config["limits.memory"] == "1GiB"
    assert config["snapshots.schedule"] == "30 20 * * *"


def test_second_run_works_offline(sandbox):
    sandbox.run("offline again", failure="offline", succeeds=True, changes_nothing=True)


def test_refuses_foreign_changes(sandbox):
    original = sandbox.read()
    for resource, key, value in CHANGED_BY_SOMEONE_ELSE:
        altered = sandbox.read()
        altered[resource]["config"][key] = value
        sandbox.save(altered)
        sandbox.run(f"changed {key}", changes_nothing=True)
        sandbox.save(original)


def test_fresh_install(sandbox):
    sandbox.empty()
    sandbox.run("fresh", succeeds=True)
    sandbox.run("repeat", succeeds=True, changes_nothing=True)
    assert sandbox.read()["instance"]["status"] == "Running"


def main():
    with tempfile.TemporaryDirectory() as folder:
        sandbox = Sandbox(Path(folder))
        test_early_failures(sandbox)
        test_resume_after_each_failure(sandbox)
        test_second_run_works_offline(sandbox)
        test_refuses_foreign_changes(sandbox)
        test_fresh_install(sandbox)


if __name__ == "__main__":
    main()
