#!/usr/bin/env python3
"""`update-guard doctor` in a real terminal (a pty): the menu shows, 3 shows the
report again, 4 saves a redacted report, q quits, and nothing runs sudo."""
import json, os, pty, select, subprocess, sys, tempfile, time

HERE = os.path.dirname(os.path.abspath(__file__))
GUARD = os.path.join(HERE, "..", "guard")
tmp = tempfile.mkdtemp()
fails = passes = 0


def ok(c, what):
    global fails, passes
    print(("PASS " if c else "FAIL ") + what)
    passes, fails = passes + (1 if c else 0), fails + (0 if c else 1)


os.makedirs(tmp + "/bin")
# a sudo that only records it was called: the doctor must not reach it unless asked
with open(tmp + "/bin/sudo", "w") as f:
    f.write("#!/bin/sh\necho called >> %s/sudo.log\n" % tmp)
os.chmod(tmp + "/bin/sudo", 0o755)
with open(tmp + "/rc.json", "w") as f:
    json.dump({"checks": [{"id": "wifi", "result": "fail", "detail": "no wireless interface"}]}, f)
with open(tmp + "/bin/omarchy-rollcall", "w") as f:
    f.write("#!/bin/sh\ncat %s/rc.json\n" % tmp)
os.chmod(tmp + "/bin/omarchy-rollcall", 0o755)
open(tmp + "/pacman.log", "w").close()
env = dict(os.environ, UG_STATE_DIR=tmp + "/state", UG_CACHE_DIR=tmp + "/cache", UG_PACMAN_LOG=tmp + "/pacman.log",
           UG_ROLLCALL=tmp + "/bin/omarchy-rollcall", UG_PKG_CACHE=tmp + "/pkg", UG_PACMAN_LOCAL=tmp + "/local",
           UG_VIRT="none", HOME=tmp, PATH=tmp + "/bin:" + os.environ["PATH"], TERM="xterm")

pid, fd = pty.fork()
if pid == 0:
    os.execve(GUARD, [GUARD, "doctor"], env)
buf = b""


def read_until(token, timeout=30):
    global buf
    end = time.time() + timeout
    while time.time() < end:
        r, _, _ = select.select([fd], [], [], 0.2)
        if r:
            try:
                chunk = os.read(fd, 4096)
            except OSError:
                break
            if not chunk:
                break
            buf += chunk
            if token.encode() in buf:
                return True
    return token.encode() in buf


ok(read_until("> "), "doctor shows its menu in a terminal")
ok(b"\033[" in buf, "doctor uses color in a terminal")
ok(b"1  Go back" in buf and b"2  Restore a snapshot" in buf, "menu offers going back and the snapshot")
buf = b""
os.write(fd, b"3\n")
ok(read_until("> ") and b"Restore the snapshot" in buf, "3 shows the report again")
buf = b""
os.write(fd, b"4\n")
ok(read_until("> ") and b"Saved: ~/update-guard-report-" in buf, "4 saves the report")
os.write(fd, b"q\n")
_, status = os.waitpid(pid, 0)
ok(os.WEXITSTATUS(status) == 0, "q quits cleanly")
saved = [f for f in os.listdir(tmp) if f.startswith("update-guard-report-")]
text = open(os.path.join(tmp, saved[0])).read() if saved else ""
ok(saved and "Update Guard report" in text and "\033[" not in text, "the saved report is plain markdown")
ok(tmp not in text, "the saved report has no home path")
ok(not os.path.exists(tmp + "/sudo.log"), "nothing ran sudo")
print("%d passed, %d failed" % (passes, fails))
sys.exit(1 if fails else 0)
