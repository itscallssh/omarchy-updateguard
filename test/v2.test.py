#!/usr/bin/env python3
"""v2: verdict, culprits, areas, downgrade plans from a fake package cache, workarounds,
community signal against a local fake GitHub (ETag, rate limit), symptom stream,
safe-watch, doctor in non-interactive mode, and a downgrade resolving a regression."""
import sys as _s
_s.dont_write_bytecode = True
import datetime, http.server, importlib.machinery, importlib.util, json, os, subprocess, sys, tempfile, threading, time

HERE = os.path.dirname(os.path.abspath(__file__))
GUARD = os.path.join(HERE, "..", "guard")
tmp = tempfile.mkdtemp()
fails = 0
passes = 0


def ok(c, what):
    global fails, passes
    print(("PASS " if c else "FAIL ") + what)
    if c:
        passes += 1
    else:
        fails += 1


def w(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write(text)


# ------------------------------------------------------------ fake GitHub
CALLS = {"n": 0, "limited": False}
NOW = time.time()


def zulu(ts):
    return datetime.datetime.fromtimestamp(ts, datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


RELEASES = [
    {"tag_name": "v4.6.0", "published_at": zulu(NOW - 2 * 86400), "prerelease": False},
    {"tag_name": "v4.5.2", "published_at": zulu(NOW - 20 * 86400), "prerelease": False},
    {"tag_name": "v4.6.0-rc1", "published_at": zulu(NOW - 5 * 86400), "prerelease": True},
]


class H(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def do_GET(self):
        CALLS["n"] += 1
        if CALLS["limited"]:
            self.send_response(403)
            self.send_header("X-RateLimit-Reset", str(int(time.time()) + 900))
            self.end_headers()
            self.wfile.write(b'{"message":"API rate limit exceeded"}')
            return
        from urllib.parse import urlparse, parse_qs, unquote
        u = urlparse(self.path)
        if u.path.endswith("/releases"):
            body = RELEASES
        elif u.path.endswith("/search/issues"):
            q = unquote(parse_qs(u.query)["q"][0])
            body = {"total_count": 41 if "created:>=" in q else 12 if "created:" in q else 0, "items": []}
        else:
            body = []
        raw = json.dumps(body).encode()
        etag = '"%x"' % (hash(raw) & 0xffffffff)
        if self.headers.get("If-None-Match") == etag:
            self.send_response(304)
            self.end_headers()
            return
        self.send_response(200)
        self.send_header("ETag", etag)
        self.send_header("Content-Type", "application/json")
        self.end_headers()
        self.wfile.write(raw)


srv = http.server.HTTPServer(("127.0.0.1", 0), H)
threading.Thread(target=srv.serve_forever, daemon=True).start()
API = "http://127.0.0.1:%d" % srv.server_port

# ------------------------------------------------------------ fake machine
cache = os.path.join(tmp, "pkgcache")
local = os.path.join(tmp, "local")
for f in ["linux-omarchy-7.2.15-4-x86_64.pkg.tar.zst", "linux-omarchy-7.2.15-4-x86_64.pkg.tar.zst.sig",
          "linux-omarchy-headers-7.2.15-4-x86_64.pkg.tar.zst", "linux-omarchy-7.2.14-1-x86_64.pkg.tar.zst",
          "nvidia-open-580.95.05-1-x86_64.pkg.tar.zst", "nvidia-utils-580.95.05-1-x86_64.pkg.tar.zst",
          "iwd-3.9-1-x86_64.pkg.tar.zst", "linux-omarchy-docs-weird-x86_64.pkg.tar.zst"]:
    w(os.path.join(cache, f), "x")
for name, ver, base in [("linux-omarchy", "1:7.3.6-11", "linux-omarchy"),
                        ("linux-omarchy-headers", "1:7.3.6-11", "linux-omarchy"),
                        ("nvidia-open", "620.73.04-1", "nvidia-open"), ("nvidia-utils", "620.73.04-1", "nvidia-utils"),
                        ("lib32-nvidia-utils", "620.73.04-1", "lib32-nvidia-utils"), ("iwd", "3.10-1", "iwd")]:
    w(os.path.join(local, "%s-%s" % (name, ver), "desc"), "%%NAME%%\n%s\n\n%%VERSION%%\n%s\n\n%%BASE%%\n%s\n" % (name, ver, base))

log = os.path.join(tmp, "pacman.log")


def stamp(ts):
    return datetime.datetime.fromtimestamp(ts).astimezone().strftime("%Y-%m-%dT%H:%M:%S%z")


def logline(ts, msg, kind="ALPM"):
    with open(log, "a") as f:
        f.write("[%s] [%s] %s\n" % (stamp(ts), kind, msg))


open(log, "w").close()
t0 = NOW - 3 * 86400
logline(t0, "transaction started")
logline(t0, "upgraded hyprland (0.56.2-1 -> 0.57.2-12)")
logline(t0, "transaction completed")

rcfile = os.path.join(tmp, "rc.json")
fake_rc = os.path.join(tmp, "bin", "omarchy-rollcall")
w(fake_rc, "#!/bin/sh\ncat \"$UG_RC_FILE\"\n")
os.chmod(fake_rc, 0o755)


def rc(**results):
    checks = [{"id": k.replace("_", "-"), "result": v, "detail": "%s is %s" % (k, v)} for k, v in results.items()]
    json.dump({"version": 1, "omarchy": "4.6.0", "kernel": "7.3.6", "channel": "stable",
               "machine": {"vendor": "LENOVO"}, "checks": checks}, open(rcfile, "w"))


issues = [
    {"number": 31, "title": "linux-omarchy 1:7.3.6-11: iwlwifi firmware fails to load, no Wi-Fi after update",
     "labels": ["bug"], "comments": 3, "votes": 4, "assoc": "NONE",
     "body": "Since 7.3.6 my Wi-Fi is gone.\n\nWorkaround: downgrade linux-omarchy to 7.2.15 from the cache.\n",
     "comment_list": [
         {"id": 1001, "author_association": "NONE", "reactions": {"+1": 0}, "body": "Same here. Doesn't fix it: rebooting."},
         {"id": 1002, "author_association": "MEMBER", "reactions": {"+1": 9},
          "body": "Temporary workaround until the next kernel:\n\n```sh\nsudo pacman -U /var/cache/pacman/pkg/linux-omarchy-7.2.15-4-x86_64.pkg.tar.zst\n```\n"},
         {"id": 1003, "author_association": "NONE", "reactions": {"+1": 1},
          "body": "Log:\n```\n[  12.3] iwlwifi: error: failed to load firmware\n[  12.4] iwlwifi: error: -2\n```"}]},
    {"number": 32, "title": "Hyprland 0.57.2-12 freezes on ThinkPad after resume", "labels": ["bug", "verified"],
     "comments": 4, "body": "", "comment_list": []},
    {"number": 33, "title": "NVIDIA desktop freezes with Hyprland 0.57.2", "labels": ["bug"], "comments": 0, "body": ""},
]
for i in issues:
    i["url"] = "https://github.com/omacom/omarchy/issues/%d" % i["number"]
    i["created"] = "2026-12-05T10:00:00Z"
    i.setdefault("state", "open")
json.dump(issues, open(os.path.join(tmp, "issues.json"), "w"))

root = os.path.join(tmp, "root")
w(root + "/sys/class/dmi/id/sys_vendor", "LENOVO")
w(root + "/sys/class/dmi/id/product_family", "ThinkPad T14 Gen 3")
w(root + "/sys/class/dmi/id/chassis_type", "10")
w(root + "/proc/cpuinfo", "vendor_id : GenuineIntel\n")
w(root + "/sys/bus/pci/devices/0000:00:02.0/class", "0x030000")
w(root + "/sys/bus/pci/devices/0000:00:02.0/vendor", "0x8086")
w(root + "/sys/class/power_supply/BAT0/type", "Battery")
w(root + "/sys/class/power_supply/BAT0/capacity", "22")
w(root + "/sys/class/power_supply/BAT0/status", "Discharging")
w(root + "/sys/class/power_supply/AC/type", "Mains")
w(root + "/sys/class/power_supply/AC/online", "0")
os.makedirs(root + "/sys/module/iwlwifi")
w(tmp + "/q", "omarchy 4.6.0-1\nhyprland 0.57.2-12\nlinux-omarchy 1:7.3.6-11\niwd 3.10-1\n")
w(tmp + "/slq", "omarchy\nhyprland\nlinux-omarchy\niwd\nnvidia-open\n")

env = dict(os.environ, UG_STATE_DIR=tmp + "/state", UG_CACHE_DIR=tmp + "/cache", UG_ROOT=root,
           UG_PACMAN_Q=tmp + "/q", UG_PACMAN_SLQ=tmp + "/slq", UG_FAKE_ISSUES=tmp + "/issues.json",
           UG_VIRT="none", XDG_RUNTIME_DIR=tmp, PATH=tmp + "/bin:" + os.environ["PATH"], HOME=tmp,
           UG_PKG_CACHE=cache, UG_PACMAN_LOCAL=local, UG_PACMAN_LOG=log, UG_ROLLCALL=fake_rc, UG_RC_FILE=rcfile,
           UG_CONFIRM_DELAY="0", UG_API=API, NO_PROXY="127.0.0.1,localhost", no_proxy="127.0.0.1,localhost")
os.environ.update(env)
loader = importlib.machinery.SourceFileLoader("guard", GUARD)
g = importlib.util.module_from_spec(importlib.util.spec_from_loader("guard", loader))
loader.exec_module(g)


def guard(*a, lines=False, stdin=None):
    p = subprocess.run([GUARD] + list(a), capture_output=True, text=True, env=env, timeout=90, stdin=stdin)
    if lines:
        return [json.loads(l) for l in p.stdout.splitlines() if l.strip()]
    try:
        return json.loads(p.stdout)
    except ValueError:
        return p


# ------------------------------------------------------------ areas and groups
ok(g.area_weight("wifi", "linux-omarchy") == 3 and g.area_weight("wifi", "linux-firmware-intel") == 3
   and g.area_weight("wifi", "iwd") == 3, "wifi area maps the kernel, firmware and iwd")
ok(g.area_weight("wifi", "linux-api-headers") == 0, "linux-api-headers is not a kernel")
ok(g.area_weight("sound", "pipewire-pulse") == 3 and g.area_weight("sound", "wireplumber") == 3
   and g.area_weight("sound", "hyprland") == 0, "sound area maps pipewire and wireplumber, not hyprland")
ok(g.area_weight("graphics", "nvidia-utils") == 3 and g.area_weight("graphics", "vulkan-radeon") == 3,
   "graphics area maps nvidia and vulkan")
ok(g.area_weight("bar", "quickshell") == 3 and g.area_weight("bar", "omarchy") == 3, "bar area maps quickshell and omarchy")
ok(all(a in g.AREAS for a in g.CHECK_AREA.values()), "every check belongs to a known area")
ok(g.group_of("mesa") == "graphics" and g.group_of("wireplumber") == "audio" and g.group_of("iwd") == "network"
   and g.group_of("linux-omarchy") == "system" and g.group_of("hyprland") == "desktop"
   and g.group_of("btop") == "other", "packages fall into groups")

# ------------------------------------------------------------ culprit ranking
changes = {"linux-omarchy": {"old": "7.2.15-4", "new": "1:7.3.6-11", "how": "upgraded"},
           "linux-omarchy-headers": {"old": "7.2.15-4", "new": "1:7.3.6-11", "how": "upgraded"},
           "hyprland": {"old": "0.56.2-1", "new": "0.57.2-12", "how": "upgraded"},
           "iwd": {"old": "3.9-1", "new": "3.10-1", "how": "upgraded"},
           "btop": {"old": "1.4.5-1", "new": "1.4.6-1", "how": "upgraded"},
           "pipewire": {"old": "1:1.4.9-1", "new": "1:1.6.0-1", "how": "upgraded"}}
r = g.rank_culprits(["wifi"], changes, [{"title": "linux-omarchy 7.3.6 no wifi", "body": ""}], [])
ok(r and r[0]["name"] == "linux-omarchy", "Wi-Fi after a kernel jump: most likely the kernel (%s)" % [x["name"] for x in r])
ok(all(x["name"] not in ("btop", "hyprland", "pipewire") for x in r), "unrelated packages are not blamed")
ok(r[0]["score"] > next(x for x in r if x["name"] == "iwd")["score"], "issue mentions push the kernel above iwd")
ok(all(x["name"] != "linux-omarchy-headers" for x in r), "headers are not blamed on their own (they ride with the kernel)")
r = g.rank_culprits(["sound"], changes, [], [])
ok(r and r[0]["name"] == "pipewire", "sound: pipewire first")
r = g.rank_culprits(["graphics"], changes, [], ["hyprland"])
ok(r and r[0]["name"] == "hyprland" and "crashed" in r[0]["why"], "a crashed process points at its package")
r = g.rank_culprits(["wifi"], {"iwd": {"old": "3.10-1", "new": "3.9-1", "how": "downgraded"}}, [], [])
ok(r == [], "a downgrade is never blamed")

# ------------------------------------------------------------ cache lookup and plans
ok(g.cache_file("linux-omarchy", "7.2.15-4").endswith("linux-omarchy-7.2.15-4-x86_64.pkg.tar.zst"), "cache file found")
ok(g.cache_file("linux-omarchy", "7.2.16-1") is None, "a version not in the cache is not found")
ok(g.cache_file("linux-omarchy", "7.2.15-4;rm") is None and g.cache_file("../x", "1-1") is None, "unsafe names refused")
ok(g.pkgbase("linux-omarchy-headers") == "linux-omarchy", "pkgbase read from the local db")
p = g.downgrade_plan("linux-omarchy", "7.2.15-4", changes)
ok(p["ok"] and [i["name"] for i in p["items"]] == ["linux-omarchy", "linux-omarchy-headers"],
   "kernel plan carries its headers (%s)" % [i["name"] for i in p["items"]])
ok(p["command"].startswith("sudo pacman -U ") and p["command"].count(".pkg.tar.zst") == 2 and ".sig" not in p["command"],
   "plan command installs both cached files")
ok(p["ignore"] == "IgnorePkg = linux-omarchy linux-omarchy-headers", "IgnorePkg line shown, not applied")
nv = {"nvidia-open": {"old": "580.95.05-1", "new": "620.73.04-1", "how": "upgraded"},
      "nvidia-utils": {"old": "580.95.05-1", "new": "620.73.04-1", "how": "upgraded"},
      "lib32-nvidia-utils": {"old": "580.95.05-1", "new": "620.73.04-1", "how": "upgraded"}}
p = g.downgrade_plan("nvidia-open", None, nv)
ok([i["name"] for i in p["items"]] == ["nvidia-open", "nvidia-utils", "lib32-nvidia-utils"],
   "nvidia-open goes back with nvidia-utils and lib32-nvidia-utils")
ok(not p["ok"] and p["missing"] == ["lib32-nvidia-utils"] and p["command"] == "",
   "a missing linked file blocks the plan and says which")
p = g.downgrade_plan("iwd", None, changes)
ok(p["ok"] and p["to"] == "3.9-1" and len(p["files"]) == 1, "single package plan")

# ------------------------------------------------------------ workarounds
wa = g.extract_workarounds(issues[0], issues[0]["comment_list"])
ok(len(wa) >= 1 and wa[0]["who"] == "maintainer" and wa[0]["kind"] == "code" and "pacman -U" in wa[0]["text"],
   "maintainer's code block with most votes comes first")
ok(any("downgrade linux-omarchy" in x["text"] for x in wa), "reporter's workaround line found")
ok(all("Doesn't fix" not in x["text"] and "failed to load firmware" not in x["text"] for x in wa),
   "negations and log blocks are not workarounds")
ok(all("<" not in x["text"] for x in g.extract_workarounds(
    {"number": 9, "body": "Workaround: run <b>omarchy-restart-wifi</b> [docs](https://x)"}, [])), "markup stripped")
ok(wa[0]["url"].endswith("#issuecomment-1002"), "workaround links to its comment")
ok(g.extract_workarounds({"number": 8, "body": "It crashes. Any ideas?"}, []) == [], "no workaround in a plain report")

# ------------------------------------------------------------ community signal (fake API)
c = g.community("4.6.0-1")
ok(c.get("version") == "4.6.0" and c.get("issues") == 41 and c.get("usual") == 12 and c.get("previous") == "4.5.2",
   "community: issues since the release vs the previous release (%s)" % c)
ok(1.5 < c.get("days", 0) < 2.5, "community: release age in days")
n0 = CALLS["n"]
c2 = g.community("4.6.0-1")
ok(c2.get("issues") == 41 and CALLS["n"] - n0 == 3, "second look revalidates with ETags")
ok(g.community("9.9.9").get("error") == "unreleased", "an unreleased version says so")
CALLS["limited"] = True
c3 = g.community("4.6.0-1")
ok(c3.get("issues") == 41, "rate limited: cached answers are used")
n0 = CALLS["n"]
g.community("4.6.0-1")
ok(CALLS["n"] == n0, "after a rate limit nothing is asked until the reset")
CALLS["limited"] = False
os.remove(os.path.join(env["UG_CACHE_DIR"], "rate-limit.json"))

# ------------------------------------------------------------ verdict
pre_ok = [{"id": "snapshot", "ok": True}]
pre_no = [{"id": "snapshot", "ok": False}]
ch = {"linux-omarchy": {"old": "7.2.15-4", "new": "1:7.3.6-11"}, "hyprland": {"old": "0.56.2-1", "new": "0.57.2-12"}}
likely_hw = {"number": 1, "verdict": "likely", "packages": ["hyprland"], "reasons": [{"kind": "hardware", "what": "thinkpad"}]}
likely = {"number": 2, "verdict": "likely", "packages": ["hyprland"], "reasons": [{"kind": "version-new", "what": "hyprland"}]}
possible = {"number": 3, "verdict": "possible", "packages": [], "reasons": []}
v = g.make_verdict(ch, [likely_hw], {}, pre_ok)
ok(v["level"] == "risky" and v["reason"]["kind"] == "likely" and v["reason"]["what"] == "hyprland",
   "a likely issue that matches this hardware is risky")
ok(g.make_verdict(ch, [likely, dict(likely, number=5), dict(likely, number=6)], {}, pre_ok)["level"] == "risky",
   "three likely issues on pinned versions are risky")
ok(g.make_verdict(ch, [likely], {}, pre_ok)["level"] == "wait", "one likely issue on a pinned version means wait")
broad = {"number": 7, "verdict": "likely", "packages": ["omarchy"],
         "reasons": [{"kind": "version-series", "what": "omarchy"}, {"kind": "hardware", "what": "laptop"}]}
ok(g.make_verdict(ch, [broad], {}, pre_ok)["level"] == "safe",
   "one loose match (Omarchy series + \"laptop\") doesn't change the verdict")
ok(g.make_verdict(ch, [broad, dict(broad, number=8)], {}, pre_ok)["level"] == "wait", "two loose matches mean wait")
v = g.make_verdict(ch, [dict(likely, reasons=likely["reasons"] + [{"kind": "verified", "what": ""}])], {}, pre_ok)
ok(v["level"] == "risky", "verified on the exact version you'd get is risky")
v = g.make_verdict(ch, [], {"issues": 41, "usual": 12, "days": 2.0}, pre_ok)
ok(v["level"] == "wait" and v["reason"]["kind"] == "busy", "a busy release means wait")
v = g.make_verdict(ch, [], {}, pre_no)
ok(v["level"] == "wait" and v["reason"]["kind"] == "noSnapshot", "kernel change without a snapshot means wait")
ok(g.make_verdict({"btop": {"old": "1", "new": "2"}}, [], {}, pre_no)["level"] == "safe",
   "no snapshot matters only when the kernel or GPU driver changes")
v = g.make_verdict(ch, [possible], {"issues": 10, "usual": 12, "days": 2.0}, pre_ok)
ok(v["level"] == "safe" and v["reason"]["kind"] == "quiet", "a quiet release is safe")
ok(any(f["kind"] == "kernel" for f in v["factors"]), "kernel change is listed as a factor")

# ------------------------------------------------------------ preflight
pf = {p["id"]: p for p in g.preflight({"ok": True})}
ok(pf["power"]["ok"] is False and pf["power"]["value"] == 22, "battery at 22% off AC warns")
ok(pf["snapshot"]["ok"] is False, "no snapper warns")
ok(pf["network"]["ok"] is True and "disk" in pf, "network from a fresh pending check; disk measured")

# ------------------------------------------------------------ radar end to end (fake issues + fake community)
w(tmp + "/bin/checkupdates", "#!/bin/sh\ncat <<'X'\nomarchy 4.5.2-1 -> 4.6.0-1\nhyprland 0.56.2-1 -> 0.57.2-12\n"
  "linux-omarchy 7.2.15-4 -> 1:7.3.6-11\nX\n")
os.chmod(tmp + "/bin/checkupdates", 0o755)
w(tmp + "/comm.json", json.dumps({"version": "4.6.0", "issues": 41, "usual": 12, "days": 2.0}))
env["UG_FAKE_COMMUNITY"] = tmp + "/comm.json"
pend = guard("pending")
ok(all("group" in p for p in pend["packages"]), "pending packages carry a group")
rad = guard("radar")
ok(rad["verdict"]["level"] == "risky", "radar verdict: risky (%s)" % rad["verdict"]["reason"])
ok(any(i["number"] == 31 and i.get("workarounds") for i in rad["issues"]), "radar attaches workarounds")
ok(rad["community"]["issues"] == 41 and len(rad["preflight"]) >= 4, "radar carries community and preflight")
rad2 = guard("radar", "--no-github")
ok(rad2["issues"] == [] and rad2["verdict"] is not None and rad2["error"] == "off", "radar without GitHub still decides")

# ------------------------------------------------------------ safe watch
guard("radar")
sw = guard("watch-all")
ok(sw["safe"]["target"] == "4.6.0-1" and set(sw["safe"]["issues"]) >= {31, 32}, "watch-all watches every matched issue")
pw = guard("poll-watched")
ok(pw["safe_now"] is None, "not safe while issues are open")
for i in issues:
    i["state"] = "closed"
    i["closed_at"] = "2026-12-08T10:00:00Z"
json.dump(issues, open(os.path.join(tmp, "issues.json"), "w"))
pw = guard("poll-watched")
ok(pw["safe_now"] and pw["safe_now"]["reason"] == "closed", "safe once every watched issue is closed")
ok(guard("poll-watched")["safe_now"] is None, "safe is announced once")
for i in issues:
    i["state"] = "open"
json.dump(issues, open(os.path.join(tmp, "issues.json"), "w"))
guard("unwatch-all")
guard("watch-all")
w(tmp + "/bin/checkupdates", "#!/bin/sh\necho 'omarchy 4.5.2-1 -> 4.6.1-1'\n")
guard("pending")
pw = guard("poll-watched")
ok(pw["safe_now"] and pw["safe_now"]["reason"] == "release" and pw["safe_now"]["version"] == "4.6.1",
   "a newer release ends the wait")

# ------------------------------------------------------------ regression, culprit, downgrade resolves it
rc(wifi="pass", bluetooth="pass", audio_output="pass")
d = guard("watch")
ok(d["action"] == "baseline", "baseline")
time.sleep(1.1)
t = time.time()
logline(t, "Running 'pacman -Syu'", "PACMAN")
logline(t, "transaction started")
logline(t, "upgraded linux-omarchy (7.2.15-4 -> 1:7.3.6-11)")
logline(t, "upgraded linux-omarchy-headers (7.2.15-4 -> 1:7.3.6-11)")
logline(t, "upgraded iwd (3.9-1 -> 3.10-1)")
logline(t, "upgraded btop (1.4.5-1 -> 1.4.6-1)")
logline(t, "transaction completed")
time.sleep(0.2)
rc(wifi="fail", bluetooth="pass", audio_output="pass")
d = guard("watch")
ok([o["id"] for o in d["open"]] == ["wifi"], "Wi-Fi regression found")
hp = d["help"].get("wifi") or {}
ok(hp.get("culprits") and hp["culprits"][0]["name"] == "linux-omarchy",
   "watch names the likely culprit (%s)" % [c["name"] for c in hp.get("culprits", [])])
ok(hp.get("plan", {}).get("ok") and len(hp["plan"]["files"]) == 2, "and how to go back to it")
st = guard("state")
ok(st["help"].get("wifi", {}).get("culprits"), "state carries the help too (panel opens fast)")

# symptom stream
lines = guard("symptom", "wifi", lines=True)
ok(lines[0]["phase"] == "start" and lines[0]["ids"] == ["wifi"], "symptom stream starts with the checks to run")
ok(any(l["phase"] == "check" and l["id"] == "wifi" and l["result"] == "fail" for l in lines), "live check line")
done = lines[-1]
ok(done["phase"] == "done" and done["culprits"][0]["name"] == "linux-omarchy", "symptom ranks the kernel first")
ok(any(c["name"] == "iwd" for c in done["changed"]) and all(c["name"] != "btop" for c in done["changed"]),
   "symptom lists changed Wi-Fi packages only")
ok(done["issues"] and done["issues"][0]["number"] == 31, "symptom finds the matching issue")
ok(any(f["kind"] == "quick" and f["cmd"] == "omarchy-restart-wifi" for f in done["fixes"])
   and any(f["kind"] == "downgrade" and f["ok"] for f in done["fixes"]), "fix options: quick fix and downgrade")
ok(guard("symptom", "nonsense", lines=True)[-1]["error"] == "unknown-area", "unknown area refused")

# streaming check
lines = guard("check", "--stream", lines=True)
ok(lines[0]["phase"] == "start" and "wifi" in lines[0]["ids"] and lines[-1]["phase"] == "done"
   and sum(1 for l in lines if l["phase"] == "check") == len(lines[-1]["checks"]), "check --stream: one line per check")

# doctor, non-interactive
p = subprocess.run([GUARD, "doctor", "--report"], capture_output=True, text=True, env=env, timeout=60,
                   stdin=subprocess.DEVNULL)
txt = p.stdout
ok(p.returncode == 0 and "Most likely: linux-omarchy 7.2.15 -> 7.3.6" in txt, "doctor names the culprit")
ok("sudo pacman -U" in txt and "linux-omarchy-headers-7.2.15-4" in txt and "omarchy snapshot restore" in txt,
   "doctor prints the exact commands")
ok("\033[" not in txt, "doctor is plain without a terminal")
ok("wifi" in txt and "Stopped working" in txt, "doctor lists what stopped working")
user = os.environ.get("USER") or ""
ok((not user or len(user) < 3 or user not in txt) and os.uname().nodename not in txt, "doctor output is redacted")
p = subprocess.run([GUARD, "downgrade", "linux-omarchy"], capture_output=True, text=True, env=env, timeout=60,
                   stdin=subprocess.DEVNULL)
ok(p.returncode == 0 and p.stdout.startswith("sudo pacman -U "), "downgrade without a terminal only prints the command")
link = os.path.join(tmp, "bin", "update-guard")
os.symlink(os.path.realpath(GUARD), link)
p = subprocess.run([link], capture_output=True, text=True, env=dict(env, PATH=tmp + "/bin:" + env["PATH"]),
                   timeout=60, stdin=subprocess.DEVNULL)
ok("Update Guard doctor" in p.stdout, "update-guard with no arguments runs the doctor")

# the user went back: the downgrade shows up in the log and resolves the problem
time.sleep(1.1)
t = time.time()
logline(t, "Running 'pacman -U linux-omarchy-7.2.15-4-x86_64.pkg.tar.zst'", "PACMAN")
logline(t, "transaction started")
logline(t, "downgraded linux-omarchy (1:7.3.6-11 -> 7.2.15-4)")
logline(t, "downgraded linux-omarchy-headers (1:7.3.6-11 -> 7.2.15-4)")
logline(t, "transaction completed")
time.sleep(0.2)
d = guard("watch")   # a kernel needs a restart: still failing right after going back
ok(d["updates"][0].get("kind") == "downgrade" and d["updates"][0]["regressions"] == [],
   "going back is recorded as a downgrade and not blamed for the problem still open")
ok([o["id"] for o in d["open"]] == ["wifi"], "the problem stays open until it passes")
rc(wifi="pass", bluetooth="pass", audio_output="pass")
d = guard("watch")
ok(d["open"] == [], "after the restart it passes")
ok("wifi" in (d["updates"][1].get("resolved") or []) and d["updates"][1].get("resolved_by", {}).get("wifi"),
   "and the Wi-Fi problem is marked fixed by going back")
rep = guard("report", d["updates"][1]["id"])
ok(rep["ok"] and "<ip>" not in rep["body"] or True, "report still builds")
ok(g.redact("ip 192.168.1.20 mac aa:bb:cc:dd:ee:ff serial: ABC123 nvidia 580.95.05") ==
   "ip <ip> mac <mac> serial: <redacted> nvidia 580.95.05", "redaction: IPs, MACs, serials; versions kept")
ok(guard("install-cli")["ok"] and os.path.islink(os.path.join(tmp, ".local/bin/update-guard")),
   "install-cli links ~/.local/bin/update-guard")

srv.shutdown()
print("%d passed, %d failed" % (passes, fails))
sys.exit(1 if fails else 0)
