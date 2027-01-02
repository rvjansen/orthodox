"""Close a PTY without SIGHUP while nx2 polls for appearance changes."""
import os
from pathlib import Path
import pty
import select
import signal
import subprocess
import sys
import tempfile
import time


def check(editor, profile):
    master, slave = pty.openpty()
    try:
        # A separate session has no controlling terminal. Closing the master
        # forces the editor to detect EOF even when no signal is delivered.
        child = subprocess.Popen(
            [editor, "--profile", profile, "nepm.rexx"],
            stdin=slave, stdout=slave, stderr=slave, start_new_session=True,
            env=dict(os.environ, TERM="xterm-256color"),
        )
    finally:
        os.close(slave)
    try:
        with os.fdopen(master, "rb", buffering=0) as terminal:
            deadline = time.monotonic() + 10
            data = b""
            while b"F4 Save" not in data:
                remaining = deadline - time.monotonic()
                if remaining <= 0 or not select.select([terminal], [], [], remaining)[0]:
                    raise RuntimeError("nx2 did not display the editor")
                chunk = terminal.read(8192)
                if not chunk:
                    raise RuntimeError("nx2 exited before the hangup")
                data += chunk
        status = child.wait(timeout=4)
        if status != 0:
            raise RuntimeError(f"nx2 exited with status {status} during terminal hangup")
    finally:
        if child.poll() is None:
            os.killpg(child.pid, signal.SIGKILL)
            child.wait()


with tempfile.TemporaryDirectory() as folder:
    profile = Path(folder) / "system.pro"
    profile.write_text("PALETTE = SOLARIZED\nAPPEARANCE = SYSTEM\n")
    check(sys.argv[1], profile)
print("nx2 terminal hangup passed")
