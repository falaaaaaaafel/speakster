import { renderDevice } from "./device.js";
import { renderDialog, renderExercise } from "./lesson.js";
import { Learner, initSync } from "./pkg/core.js";
import units from "./pkg/units.js";
import wasm from "./pkg/wasm.js";
import type { Course } from "./types.js";
import { byId, display, foreign, h, mixed } from "./ui.js";
import { findVoice, onVoices, speak } from "./voice.js";

const LOG = "speakster.log.v1";
const LANG = "speakster.lang.v1";

/** Storage can be missing or refused; the lesson still works without it. */
function stored(key: string): string {
  try { return localStorage.getItem(key) ?? ""; } catch { return ""; }
}
function store(key: string, value: string): void {
  try { localStorage.setItem(key, value); } catch { /* not kept between visits */ }
}

function start(): void {
  const begun = performance.now();
  initSync({ module: Uint8Array.from(atob(wasm), (c) => c.charCodeAt(0)) });
  let learner: Learner;
  try { learner = new Learner(stored(LOG)); } catch { learner = new Learner(""); }
  const loadMs = performance.now() - begun;

  const courses = units;
  let course = courses.find((c) => c.pack.tag === stored(LANG)) ?? courses[0]!;
  let at = 0;
  const save = () => store(LOG, learner.export_log());
  const go = (i: number) => {
    at = i;
    renderExercise(course, at, learner, save, go);
  };

  const tabs = byId("languages");
  tabs.append(...courses.map((c) =>
    h("button", { type: "button", "data-tag": c.pack.tag, click: () => { course = c; at = 0; store(LANG, c.pack.tag); render(); } }, c.pack.name)));

  function items(): void {
    const { pack, unit } = course;
    byId("greeting").replaceChildren(foreign(pack, unit.items[0]!.text));
    byId("items").replaceChildren(...unit.items.map((item) => {
      const voice = findVoice(pack, item.variety);
      return h("li", {},
        h("div", { class: "word" }, foreign(pack, item.text),
          item.reading && display.reading ? h("span", { class: "reading" }, item.reading) : null),
        h("p", {}, item.meaning, " ", item.variety === "netral" ? null : h("span", { class: "variety" }, item.variety)),
        voice ? h("button", { type: "button", "aria-label": `Dengarkan: ${item.meaning}`, click: () => speak(voice, item.text, course.pace) }, "Dengar") : null);
    }));
  }

  function render(): void {
    const { pack, unit } = course;
    tabs.querySelectorAll("button").forEach((b) => b.setAttribute("aria-pressed", String(b.dataset.tag === pack.tag)));
    byId("goal").textContent = unit.goal;
    byId("persona").replaceChildren("Lawan bicara: ", foreign(pack, unit.persona), ", tokoh buatan AI");
    byId("note-title").textContent = unit.note.title;
    byId("note-body").replaceChildren(mixed(unit.note.body));
    byId("harakat-row").hidden = !pack.rtl;
    byId("reading-row").hidden = !pack.needs_reading;
    items();
    go(at);
    renderDialog(course);
  }

  for (const key of ["harakat", "reading"] as const) {
    byId(key).addEventListener("change", (e) => {
      display[key] = (e.target as HTMLInputElement).checked;
      render();
    });
  }
  render();
  onVoices(items);
  renderDevice(courses, loadMs);
  byId("speed").textContent = `Inti Rust siap dalam ${loadMs.toFixed(0)} ms.`;
  document.body.dataset.ready = "true";
}

try {
  start();
} catch (error) {
  byId("failed").hidden = false;
  byId("failed-reason").textContent = String(error);
}
