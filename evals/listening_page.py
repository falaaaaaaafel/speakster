"""Builds the page where a person guesses the mood of each clip. No server needed."""

import base64
import io
import json

import soundfile as sf

PAGE = r"""<!doctype html><html lang="id"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Uji ekspresi Speakster</title>
<style>
body{margin:0}
.lab{color-scheme:light dark;--line:light-dark(#d5d9d6,#3c4340);--soft:light-dark(#f3f5f3,#1f2422);--on:light-dark(#14533f,#8fd6bb);font:16px/1.5 system-ui,sans-serif;padding:16px max(16px,calc(50% - 22rem));background:light-dark(#fff,#161a18);color:light-dark(#1b211e,#e8ece9)}
.lab h1{font-size:1.5rem;line-height:1.2;margin:0 0 8px}.lab h2{font-size:1.2rem;line-height:1.3;margin:32px 0 8px}.lab p{margin:0 0 12px}
.lab ol{list-style:none;margin:0;padding:0}.lab li{padding:12px 0;border-top:1px solid var(--line)}
.lab audio{width:100%;height:40px;display:block;margin:4px 0 8px}.lab fieldset{border:0;margin:0;padding:0;display:flex;flex-wrap:wrap;gap:8px}
.lab legend{float:left;margin-inline-end:8px;font-weight:600;padding:8px 0}
.lab label{display:flex;align-items:center;gap:6px;min-height:40px;padding:0 12px;border:1px solid var(--line);border-radius:8px;background:var(--soft);cursor:pointer}
.lab label:has(:checked){border-color:var(--on);box-shadow:inset 0 0 0 1px var(--on)}
.lab button{font:inherit;font-weight:600;min-height:44px;padding:0 20px;border:0;border-radius:8px;background:light-dark(#14533f,#8fd6bb);color:light-dark(#fff,#10211b);cursor:pointer}
.lab textarea{width:100%;box-sizing:border-box;height:18rem;margin-top:12px;font:14px/1.5 ui-monospace,monospace}.lab :focus-visible{outline:3px solid var(--on);outline-offset:2px}
</style>
<main class="lab"><h1>Uji ekspresi Speakster</h1>
<p>Semua suara ini buatan AI. Kalimat di bagian 1 selalu berarti “Budi sudah di sini, dan kelasnya sudah mulai”, jadi dengarkan nadanya saja.</p>
<p>__LEGEND__</p>
<h2>1. Perasaan apa yang kamu dengar?</h2><ol id="guess"></ol>
<h2>2. Apakah versi A1 masih terdengar wajar?</h2><p>Versi A1 lebih pelan dan jedanya lebih panjang.</p><ol id="pace"></ol>
<h2>3. Hasil</h2><p><button type="button" id="done">Lihat dan salin hasil</button> <span id="status" role="status"></span></p>
<textarea id="out" hidden readonly aria-label="Hasil uji"></textarea></main>
<script>
(() => {
const data = JSON.parse(new TextDecoder().decode(Uint8Array.from(atob("__DATA__"), c => c.charCodeAt(0))));
const make = (tag, props = {}, ...kids) => { const e = Object.assign(document.createElement(tag), props); e.append(...kids); return e; };
const sound = (mp3, name) => { const a = make("audio", {controls: true, preload: "metadata", src: "data:audio/mpeg;base64," + mp3}); a.setAttribute("aria-label", name); return a; };
const choices = (name, title, options) => make("fieldset", {}, make("legend", {textContent: title}),
  ...options.map(o => make("label", {}, make("input", {type: "radio", name, value: o}), o)));
const picked = name => document.querySelector(`.lab input[name="${name}"]:checked`)?.value;
const el = id => document.getElementById(id);
data.clips.forEach((c, i) => el("guess").append(make("li", {}, sound(c.mp3, `Klip ${i + 1}`), choices(`g${i}`, `Klip ${i + 1}`, data.moods))));
data.pairs.forEach((p, i) => el("pace").append(make("li", {}, make("strong", {textContent: p.variety}), make("div", {textContent: "Tempo asli"}), sound(p.natural, `${p.variety}, tempo asli`),
  make("div", {textContent: "Versi A1"}), sound(p.level, `${p.variety}, versi A1`), choices(`p${i}`, "Versi A1", ["Wajar", "Aneh"]))));
el("done").addEventListener("click", async () => {
  const missing = data.clips.filter((_, i) => !picked(`g${i}`)).length + data.pairs.filter((_, i) => !picked(`p${i}`)).length;
  if (missing) { el("status").textContent = `Masih ada ${missing} pertanyaan yang belum dijawab.`; return; }
  const right = c => c.mood === picked(`g${data.clips.indexOf(c)}`);
  const total = data.clips.filter(right).length, lines = [], weak = [];
  for (const v of new Set(data.clips.map(c => c.variety))) {
    const own = data.clips.filter(c => c.variety === v), n = own.filter(right).length;
    if (n < 2) weak.push(v);
    lines.push(`${v}: ${n} dari ${own.length}` + own.filter(c => !right(c)).map(c => `; ${c.mood} terdengar ${picked(`g${data.clips.indexOf(c)}`)}`).join(""));
  }
  const pass = total >= data.need && !weak.length;
  el("out").value = [`Tebakan emosi: ${total} dari ${data.clips.length} benar (perlu ${data.need}). ${pass ? "LULUS" : "BELUM LULUS"}`,
    ...(weak.length ? [`Ragam di bawah 2 dari 3: ${weak.join(", ")}`] : []), ...lines,
    "Versi A1: " + data.pairs.map((p, i) => `${p.variety} ${picked(`p${i}`).toLowerCase()}`).join(", "), "", data.report].join("\n");
  el("out").hidden = false;
  try { await navigator.clipboard.writeText(el("out").value); el("status").textContent = "Tersalin. Tempel di percakapan dengan Claude."; }
  catch { el("out").select(); el("status").textContent = "Belum tersalin. Salin teks di bawah ini, lalu tempel di percakapan dengan Claude."; }
});
})();
</script></html>"""


def mp3(wave, rate):
    out = io.BytesIO()
    sf.write(out, wave, rate, format="MP3")
    return base64.b64encode(out.getvalue()).decode()


def page(clips, pairs, moods, report, need):
    """clips: [{variety, mood, mp3}], pairs: [{variety, natural, level}], moods: {name: explanation}."""
    data = {"clips": clips, "pairs": pairs, "moods": list(moods), "report": report, "need": need}
    legend = " ".join(f"<strong>{name}</strong>: {text}." for name, text in moods.items())
    packed = base64.b64encode(json.dumps(data).encode()).decode()
    return PAGE.replace("__LEGEND__", legend).replace("__DATA__", packed)
