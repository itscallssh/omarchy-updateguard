// en and fa carry the same keys, plurals keep "other", and every key the QML
// asks for exists.
const fs = require("fs"), path = require("path")
const dir = path.join(__dirname, "..")
const en = JSON.parse(fs.readFileSync(path.join(dir, "i18n/en.json")))
const fa = JSON.parse(fs.readFileSync(path.join(dir, "i18n/fa.json")))
let bad = 0
for (const k of Object.keys(en)) if (!(k in fa)) { console.log("FAIL fa missing " + k); bad++ }
for (const k of Object.keys(fa)) if (!(k in en)) { console.log("FAIL en missing " + k); bad++ }
for (const [name, cat] of [["en", en], ["fa", fa]])
  for (const [k, v] of Object.entries(cat))
    if (typeof v === "object" && !v.other) { console.log(`FAIL ${name} ${k} has no "other"`); bad++ }
const used = new Set()
for (const f of fs.readdirSync(dir).filter(f => f.endsWith(".qml"))) {
  const src = fs.readFileSync(path.join(dir, f), "utf8")
  for (const m of src.matchAll(/\b(?:tr|trn|fmt|t|tn)\("([a-zA-Z.\-]+)"/g)) used.add(m[1])
}
for (const k of used) if (!(k in en)) { console.log("FAIL key used but missing: " + k); bad++ }
if (bad) process.exit(1)
console.log(`i18n: ${Object.keys(en).length} keys in sync, ${used.size} used keys present`)
