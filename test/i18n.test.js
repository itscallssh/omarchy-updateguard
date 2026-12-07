// en and fa carry the same keys, plurals keep "other", every key the QML asks
// for exists, and every key built at run time ("area." + id) exists for each id.
const fs = require("fs"), path = require("path")
const dir = path.join(__dirname, "..")
const en = JSON.parse(fs.readFileSync(path.join(dir, "i18n/en.json")))
const fa = JSON.parse(fs.readFileSync(path.join(dir, "i18n/fa.json")))
let bad = 0
for (const k of Object.keys(en)) if (!(k in fa)) { console.log("FAIL fa missing " + k); bad++ }
for (const k of Object.keys(fa)) if (!(k in en)) { console.log("FAIL en missing " + k); bad++ }
for (const [name, cat] of [["en", en], ["fa", fa]])
  for (const [k, v] of Object.entries(cat)) {
    if (typeof v === "object" && !v.other) { console.log(`FAIL ${name} ${k} has no "other"`); bad++ }
    const s = typeof v === "object" ? Object.values(v).join(" ") : v
    if (/<[a-z]/i.test(s)) { console.log(`FAIL ${name} ${k} looks like markup`); bad++ }
  }
// placeholders agree between languages
for (const k of Object.keys(en)) {
  const ph = v => [...new Set((typeof v === "object" ? Object.values(v).join(" ") : v).match(/%\d/g) || [])].sort().join()
  if (k in fa && ph(en[k]) !== ph(fa[k]) && !(typeof fa[k] === "object" && !fa[k].one)) { console.log(`FAIL placeholders differ in ${k}`); bad++ }
}
const used = new Set(), prefixes = new Set()
const srcs = fs.readdirSync(dir).filter(f => f.endsWith(".qml")).map(f => fs.readFileSync(path.join(dir, f), "utf8"))
for (const src of srcs)
  for (const m of src.matchAll(/\b(?:tr|trn|fmt|t|tn)\("([a-zA-Z.\-]+)"/g)) (m[1].endsWith(".") ? prefixes : used).add(m[1])
for (const k of used) if (!(k in en)) { console.log("FAIL key used but missing: " + k); bad++ }
// keys built from a prefix: each value the code can produce
const all = srcs.join("\n")
const dynamic = {
  "area.": ["wifi", "bluetooth", "sound", "microphone", "display", "graphics", "bar", "input", "sleep", "boot", "other"],
  "group.": ["system", "graphics", "audio", "network", "desktop", "other"],
  "fix.": ["omarchy-restart-wifi", "omarchy-restart-bluetooth", "omarchy-restart-audio", "omarchy-restart-shell"],
  "preHelp.": ["disk", "snapshot", "power", "network", "lock"],
  "tab.": ["update", "health", "history"],
  "check.": ["wifi", "bluetooth", "audio-output", "audio-input", "panel", "backlight", "touchpad", "graphics", "battery",
             "services", "user-services", "hyprland-config", "crashes"],
}
for (const p of prefixes) if (!(p in dynamic)) { console.log("FAIL dynamic key family not listed in the test: " + p); bad++ }
for (const [p, ids] of Object.entries(dynamic)) for (const id of ids) if (!(p + id in en)) { console.log("FAIL missing " + p + id); bad++ }
// the guard's areas and the picker's tiles agree with the list above
const guard = fs.readFileSync(path.join(dir, "guard"), "utf8")
for (const a of dynamic["area."]) {
  if (!new RegExp(`^    "${a}": \\{`, "m").test(guard)) { console.log("FAIL guard has no area " + a); bad++ }
  if (!all.includes(`area: "${a}"`)) { console.log("FAIL picker has no tile for " + a); bad++ }
}
if (bad) process.exit(1)
console.log(`i18n: ${Object.keys(en).length} keys in sync, ${used.size} used keys and ${prefixes.size} key families present`)
