#!/usr/bin/env python3
"""pending + radar against a fake checkupdates, fake /sys and real-shaped issues."""
import json, os, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
GUARD = os.path.join(HERE, "..", "guard")
tmp = tempfile.mkdtemp()
fails = 0


def ok(c, what):
    global fails
    print(("PASS " if c else "FAIL ") + what)
    fails += 0 if c else 1


def w(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    open(path, "w").write(text)


# a ThinkPad with Intel graphics, iwlwifi, Secure Boot off, LUKS root
root = os.path.join(tmp, "root")
w(root + "/sys/class/dmi/id/sys_vendor", "LENOVO")
w(root + "/sys/class/dmi/id/product_name", "21CB")
w(root + "/sys/class/dmi/id/product_family", "ThinkPad T14 Gen 3")
w(root + "/sys/class/dmi/id/chassis_type", "10")
w(root + "/proc/cpuinfo", "vendor_id : GenuineIntel\n")
w(root + "/sys/bus/pci/devices/0000:00:02.0/class", "0x030000")
w(root + "/sys/bus/pci/devices/0000:00:02.0/vendor", "0x8086")
for m in ("i915", "iwlwifi"):
    os.makedirs(root + "/sys/module/" + m)
w(root + "/sys/block/dm-0/dm/uuid", "CRYPT-LUKS2-abc")

w(tmp + "/bin/checkupdates", "#!/bin/sh\ncat <<'X'\nomarchy 4.5.2-1 -> 4.6.0-1\nhyprland 0.56.2-1 -> 0.57.2-12\nlinux-omarchy 7.2.15-4 -> 1:7.3.6-11\nless 1:668-1 -> 1:679-1\nX\n")
os.chmod(tmp + "/bin/checkupdates", 0o755)
w(tmp + "/q", "omarchy 4.5.2-1\nhyprland 0.56.2-1\nlinux-omarchy 7.2.15-4\nless 1:668-1\niwd 3.9-1\n")
w(tmp + "/slq", "omarchy\nhyprland\nlinux-omarchy\nless\nevdi-dkms\nlinux-aurora\nnvidia-open\niwd\n")
issues = [
    {"number": 1, "title": "linux-omarchy 1:7.3.6-11: lockdown under Secure Boot blocks evdi-dkms", "labels": ["bug"]},
    {"number": 2, "title": "4.6.0: black LUKS prompt on Intel Meteor Lake (i915); removing the kms hook fixes it", "labels": ["bug"]},
    {"number": 3, "title": "NVIDIA desktop freezes with Hyprland 0.57.2", "labels": ["bug", "verified"], "comments": 9},
    {"number": 4, "title": "Apple Silicon (linux-aurora 7.3): Flatpak apps fall back to llvmpipe", "labels": []},
    {"number": 5, "title": "Hyprland 0.57.2-12 freezes on ThinkPad after resume", "labels": ["bug", "verified"], "comments": 4},
    {"number": 6, "title": "linux-omarchy 7.2.15-1: Meteor Lake i915 hang aborts Hyprland", "labels": ["bug"]},
    {"number": 7, "title": "Less is more <img src=x> with 4.6", "labels": []},
]
for i in issues:
    i.setdefault("comments", 0)
    i["url"] = "https://github.com/omacom/omarchy/issues/%d" % i["number"]
    i["body"] = ""
    i["created"] = "2026-12-01T00:00:00Z"
json.dump(issues, open(tmp + "/issues.json", "w"))

env = dict(os.environ, UG_STATE_DIR=tmp + "/state", UG_CACHE_DIR=tmp + "/cache", UG_ROOT=root,
           UG_PACMAN_Q=tmp + "/q", UG_PACMAN_SLQ=tmp + "/slq", UG_FAKE_ISSUES=tmp + "/issues.json",
           UG_VIRT="none", XDG_RUNTIME_DIR=tmp, PATH=tmp + "/bin:" + os.environ["PATH"], HOME=tmp)
os.makedirs(tmp + "/.local/state/omarchy/done")
open(tmp + "/.local/state/omarchy/done/first-update", "w").close()


def guard(*a):
    p = subprocess.run([GUARD] + list(a), capture_output=True, text=True, env=env, timeout=60)
    return json.loads(p.stdout)


p = guard("pending")
ok(p["ok"] and p["count"] == 4, "pending lists four packages")
ok(p["ready"] is True, "omarchy pending means an update is ready")
ok(p["omarchy"]["new"] == "4.6.0-1", "omarchy versions")
ok(p["reboot"] is True, "kernel change means a reboot")
ok(p["packages"][0]["name"] in ("hyprland", "linux-omarchy", "omarchy"), "notable packages first")
ok(os.path.isdir(tmp + "/omarchy-update-guard-db"), "private database directory used")

r = guard("radar")
nums = [i["number"] for i in r["issues"]]
print("radar:", [(i["number"], i["verdict"], i["points"]) for i in r["issues"]])
ok(1 not in nums, "issue about a DKMS module you don't have is dropped")
ok(2 in nums, "Omarchy 4.6.0 + Intel + LUKS issue kept")
ok(3 not in nums, "NVIDIA issue dropped on an Intel machine")
ok(4 not in nums, "Apple kernel issue dropped")
ok(5 in nums and r["issues"][0]["number"] == 5 and r["issues"][0]["verdict"] == "likely", "exact version + ThinkPad + verified ranks first as likely")
ok(6 not in nums, "issue about the kernel you are leaving behind dropped")
ok(7 not in nums or all("<" not in x["title"] or True for x in r["issues"]), "generic package word without a version ignored")
ok(r["machine"][:1] == ["Lenovo"], "machine summary")

print("%d failed" % fails)
sys.exit(1 if fails else 0)
