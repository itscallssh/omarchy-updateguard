#!/usr/bin/env python3
"""Update Guard state machine against a fake rollcall and a fake pacman.log."""
import datetime, json, os, subprocess, sys, tempfile, time

HERE = os.path.dirname(os.path.abspath(__file__))
GUARD = os.path.join(HERE, "..", "guard")
tmp = tempfile.mkdtemp()
rcfile = os.path.join(tmp, "rc.json")
fake_rc = os.path.join(tmp, "omarchy-rollcall")
with open(fake_rc, "w") as f:
    f.write("#!/bin/sh\ncat \"$UG_RC_FILE\"\n")
os.chmod(fake_rc, 0o755)
log = os.path.join(tmp, "pacman.log")
open(log, "w").close()

env = dict(os.environ, UG_STATE_DIR=os.path.join(tmp, "state"), UG_CACHE_DIR=os.path.join(tmp, "cache"),
           UG_PACMAN_LOG=log, UG_ROLLCALL=fake_rc, UG_RC_FILE=rcfile, UG_CONFIRM_DELAY="0",
           UG_PACMAN_Q=os.path.join(tmp, "q"), UG_PACMAN_SLQ=os.path.join(tmp, "slq"),
           UG_FAKE_ISSUES=os.path.join(tmp, "issues.json"), UG_VIRT="none", PATH=tmp + ":" + os.environ["PATH"])
open(env["UG_PACMAN_Q"], "w").write("wpa 1\n")
open(env["UG_PACMAN_SLQ"], "w").write("wpa\n")
json.dump([], open(env["UG_FAKE_ISSUES"], "w"))

fails = 0


def rc(**results):
    checks = [{"id": k.replace("_", "-"), "result": v, "detail": "%s is %s" % (k, v)} for k, v in results.items()]
    json.dump({"version": 1, "omarchy": "4.6.0", "kernel": "7.3.6", "channel": "stable",
               "machine": {"vendor": "LENOVO", "product": "ThinkPad"}, "checks": checks}, open(rcfile, "w"))


def guard(*args):
    p = subprocess.run([GUARD] + list(args), capture_output=True, text=True, env=env, timeout=60)
    try:
        return json.loads(p.stdout)
    except ValueError:
        print("BAD OUTPUT", args, p.stdout, p.stderr)
        raise


def ok(cond, what):
    global fails
    print(("PASS " if cond else "FAIL ") + what)
    if not cond:
        fails += 1


def logline(ts, msg, kind="ALPM"):
    stamp = datetime.datetime.fromtimestamp(ts).astimezone().strftime("%Y-%m-%dT%H:%M:%S%z")
    with open(log, "a") as f:
        f.write("[%s] [%s] %s\n" % (stamp, kind, msg))


rc(wifi="pass", bluetooth="pass", audio_output="pass", graphics="pass")
d = guard("watch")
ok(d["action"] == "baseline", "first watch takes a baseline")
time.sleep(1.1)

t = time.time()
logline(t, "Running 'pacman -Syu --noconfirm'", "PACMAN")
logline(t, "upgraded omarchy (4.5.2-1 -> 4.6.0-1)")
logline(t, "upgraded linux-omarchy (7.2.15-4 -> 1:7.3.6-11)")
logline(t, "upgraded hyprland (0.56.2-1 -> 0.57.2-12)")
logline(t, "installed foo (1.0-1)")
time.sleep(0.2)
rc(wifi="fail", bluetooth="pass", audio_output="pass", graphics="pass")
d = guard("watch")
ok(d["action"] == "update", "an upgrade in pacman.log is noticed")
u = d["updates"][0]
ok(u["omarchy"]["old"] == "4.5.2-1" and u["omarchy"]["new"] == "4.6.0-1", "Omarchy versions read from the log")
ok(u["kernel"]["name"] == "linux-omarchy", "kernel package found")
ok([r["id"] for r in u["regressions"]] == ["wifi"], "wifi regression attributed to the update")
ok([o["id"] for o in d["open"]] == ["wifi"], "wifi stays open")

rep = guard("report", u["id"])
ok(rep["ok"] and "wifi" in rep["body"] and "4.6.0-1" in rep["body"], "report names the regression and versions")
user = os.environ.get("USER") or ""
ok(not user or len(user) < 3 or user.lower() not in rep["body"].lower(), "report carries no username")
ok(rep["url"].startswith("https://github.com/omacom/omarchy/issues/new?"), "report opens a prefilled issue")

d = guard("watch")
ok(d["action"] == "steady" and [o["id"] for o in d["open"]] == ["wifi"], "a still-broken check stays open")

rc(wifi="pass", bluetooth="pass", audio_output="pass", graphics="pass")
d = guard("watch")
ok(d["open"] == [] and "wifi" in (d["updates"][0].get("resolved") or []), "wifi marked resolved once it passes")

# a failure with no update is a blip first, then the new normal; never blamed on an update
rc(wifi="pass", bluetooth="pass", audio_output="fail", graphics="pass")
d = guard("watch")
st = json.load(open(os.path.join(env["UG_STATE_DIR"], "state.json")))
ok(st["baseline"]["checks"]["audio-output"]["result"] == "pass" and "audio-output" in st["suspect"], "first fail without update is only suspect")
d = guard("watch")
st = json.load(open(os.path.join(env["UG_STATE_DIR"], "state.json")))
ok(st["baseline"]["checks"]["audio-output"]["result"] == "fail", "second fail becomes the baseline")
time.sleep(1.1)
t = time.time()
logline(t, "upgraded mesa (1:26.2.5-1 -> 1:26.3.1-1)")
time.sleep(0.2)
d = guard("watch")
ok(d["updates"][0]["regressions"] == [], "an old failure is not blamed on the next update")

# a transient failure that passes on the recheck is not a regression
time.sleep(1.1)
flaky = os.path.join(tmp, "omarchy-rollcall")
open(flaky, "w").write("#!/bin/sh\nif [ \"$#\" -gt 1 ]; then sed 's/\"fail\"/\"pass\"/' \"$UG_RC_FILE\"; else cat \"$UG_RC_FILE\"; fi\n")
rc(wifi="pass", bluetooth="fail", audio_output="fail", graphics="pass")
t = time.time()
logline(t, "upgraded bluez (5.80-1 -> 5.81-1)")
time.sleep(0.2)
d = guard("watch")
ok(d["updates"][0]["regressions"] == [], "a failure gone on the recheck is not reported")

ok(guard("selftest")["ok"], "matcher selftest")
print("%d failed" % fails)
sys.exit(1 if fails else 0)
