#!/bin/sh
# Builds the app into web/dist. Needs cargo, wasm-bindgen 0.2.130 and `npm ci --prefix web`.
set -eu
cd "$(dirname "$0")/.."
cargo build -q -p speakster-wasm --target wasm32-unknown-unknown --release
rm -rf web/dist web/src/pkg
wasm-bindgen --target web --out-dir web/src/pkg --out-name core target/wasm32-unknown-unknown/release/speakster_wasm.wasm
cargo run -q -p cli -- export content/a1-01 web/src/pkg/units.json
mkdir -p web/dist/audio web/dist/img
cp content/img/*.webp web/dist/img/
# The page host may not serve .wasm or .json, so both travel as modules.
node -e '
const fs = require("fs"), dir = "web/src/pkg/", audio = "content/audio/";
const courses = JSON.parse(fs.readFileSync(dir + "units.json", "utf8"));
const lines = [];
for (const { unit } of courses) {
  if (!fs.existsSync(audio + unit.id)) continue;
  fs.mkdirSync("web/dist/audio/" + unit.id);
  const files = new Set(fs.readdirSync(audio + unit.id).filter((f) => f.endsWith(".mp3")));
  for (const f of files) {
    const line = f.slice(0, -4);
    if (files.has(line + "-asli.mp3")) lines.push(unit.id + "/" + line);
    fs.copyFileSync(audio + unit.id + "/" + f, "web/dist/audio/" + unit.id + "/" + f);
  }
}
if (fs.existsSync(audio + "music")) fs.cpSync(audio + "music", "web/dist/audio/music", { recursive: true });
fs.writeFileSync(dir + "wasm.ts", `export default "${fs.readFileSync(dir + "core_bg.wasm").toString("base64")}";\n`);
fs.writeFileSync(dir + "units.ts", `import type { Course } from "../types.js";\nconst units: Course[] = ${JSON.stringify(courses)};\nexport default units;\n`);
fs.writeFileSync(dir + "audio.ts", `const lines: string[] = ${JSON.stringify(lines)};\nexport default lines;\n`);
console.log(lines.length + " recorded lines");
'
web/node_modules/.bin/tsc -p web
web/node_modules/.bin/esbuild web/src/main.ts --bundle --splitting --format=esm --target=es2022 --minify --outdir=web/dist --log-level=warning
cp web/src/index.html web/src/style.css web/dist/
