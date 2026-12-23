#!/bin/sh
# Builds the Phase 0 test page into web/dist. Needs cargo, wasm-bindgen 0.2.130 and tsc.
set -eu
cd "$(dirname "$0")/.."
cargo build -q -p speakster-wasm --target wasm32-unknown-unknown --release
rm -rf web/dist web/src/pkg
wasm-bindgen --target web --out-dir web/src/pkg --out-name core target/wasm32-unknown-unknown/release/speakster_wasm.wasm
cargo run -q -p cli -- export content/a1-01 web/src/pkg/units.json
# The page host may not serve .wasm or .json, so both travel as modules.
node -e '
const fs = require("fs"), dir = "web/src/pkg/";
fs.writeFileSync(dir + "wasm.ts", `export default "${fs.readFileSync(dir + "core_bg.wasm").toString("base64")}";\n`);
fs.writeFileSync(dir + "units.ts", `import type { Course } from "../types.js";\nconst units: Course[] = ${fs.readFileSync(dir + "units.json", "utf8")};\nexport default units;\n`);
'
tsc -p web
mkdir -p web/dist/pkg
cp web/src/pkg/core.js web/dist/pkg/core.js
cp web/src/index.html web/src/style.css web/dist/
