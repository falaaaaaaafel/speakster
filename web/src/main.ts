import { Learner, initSync } from "./pkg/core.js";
import recorded from "./pkg/audio.js";
import courses from "./pkg/units.js";
import wasm from "./pkg/wasm.js";
import { clipOf, itemOf, runSession, type App } from "./session.js";
import { settingsView } from "./settings.js";
import { silence, sound, soundButton } from "./sound.js";
import { read, write } from "./store.js";
import type { Course, Known, Today } from "./types.js";
import { button, byId, display, foreign, h, inDays, reading } from "./ui.js";

const LOG = "speakster.log.v1";
const LANG = "speakster.lang.v1";
const SETTINGS = "speakster.settings.v1";

/** Days on the learner's own clock, so that a new day starts at their midnight. */
const now = () => (Date.now() - new Date().getTimezoneOffset() * 60_000) / 86_400_000;

const VIEWS = { today: "Hari Ini", progress: "Kemajuan", settings: "Pengaturan" };
type View = keyof typeof VIEWS;

function start(): void {
  initSync({ module: Uint8Array.from(atob(wasm), (c) => c.charCodeAt(0)) });
  const lessons = JSON.stringify(courses);
  const fresh = (saved: string) => new Learner(saved, lessons, recorded);
  let learner: Learner;
  try {
    learner = fresh(read(LOG));
  } catch {
    write(`${LOG}.broken`, read(LOG)); // kept, because the next save replaces it
    learner = fresh("");
  }
  try { Object.assign(sound, JSON.parse(read(SETTINGS) || "{}").sound); } catch { /* defaults */ }
  try { Object.assign(display, JSON.parse(read(SETTINGS) || "{}").display); } catch { /* defaults */ }

  const main = byId("view");
  const nav = byId("nav");
  let tag = read(LANG);
  const own = () => courses.filter((c) => c.pack.tag === tag);

  let written = read(LOG);
  const keep = (log: string) => {
    written = log;
    write(LOG, log);
  };

  const app: App = {
    get learner() { return learner; },
    view: main,
    now,
    course: (unit) => courses.find((c) => c.unit.id === unit)!,
    save() {
      const saved = read(LOG);
      if (saved !== written) {
        try { learner.import_log(saved); } catch { /* another tab left something unreadable */ }
      }
      keep(learner.export_log());
    },
    home: () => open("today"),
  };

  for (const [view, name] of Object.entries(VIEWS)) nav.append(button(name, () => open(view as View)));

  function open(view: View, move = true): void {
    silence();
    const first = own()[0];
    document.body.dataset.view = first ? view : "welcome";
    nav.hidden = !first;
    [...nav.children].forEach((b, i) => {
      if (Object.keys(VIEWS)[i] === view) b.setAttribute("aria-current", "page");
      else b.removeAttribute("aria-current");
    });
    if (!first) welcome();
    else if (view === "today") today(first);
    else if (view === "progress") progress(first);
    else main.replaceChildren(settingsView({
      pack: first.pack,
      changed: () => write(SETTINGS, JSON.stringify({ sound, display })),
      backup: () => learner.export_log(),
      restore: (text) => {
        const added = learner.import_log(text);
        keep(learner.export_log());
        return added;
      },
      erase: () => {
        learner = fresh("");
        keep("");
      },
    }));
    if (move) main.querySelector<HTMLElement>("h1")?.focus({ preventScroll: true });
    scrollTo(0, 0);
  }

  function choose(next: string): void {
    tag = next;
    write(LANG, next);
    open("today");
  }

  function welcome(): void {
    main.replaceChildren(
      h("div", { class: "intro wrap" },
        h("p", { class: "brand" }, "Speakster"),
        h("h1", { tabindex: "-1" }, "Mau belajar bahasa apa?"),
        h("p", {}, "Mulai dari nol, dijelaskan dalam bahasa Indonesia. Kamu bisa berganti kapan saja.")),
      h("ul", { class: "greetings" }, ...courses.map(({ pack, unit }) =>
        h("li", {}, h("button", { type: "button", click: () => choose(pack.tag) },
          foreign(pack, unit.items[0]!.text), h("span", {}, pack.name))))));
  }

  function begin(purpose: "lesson" | "review", course: Course): void {
    if (!learner.start(course.unit.language, purpose, now())) return open("today");
    document.body.dataset.view = "session";
    nav.hidden = true;
    runSession(app, course.unit.language);
  }

  function today(first: Course): void {
    const { pack } = first;
    const plan: Today = JSON.parse(learner.today(first.unit.language, now()));
    const known: Known[] = JSON.parse(learner.progress(first.unit.language, now()));
    const { lesson } = plan;
    const unit = app.course(lesson?.unit ?? own().at(-1)!.unit.id).unit;
    const met = known.filter((k) => k.unit === unit.id).length;
    const part = lesson && lesson.parts > 1 ? `, bagian ${lesson.part} dari ${lesson.parts}` : "";
    const wait = plan.wait_days === null ? "" : `Ulangan berikutnya ${inDays(plan.wait_days)}.`;
    const say = {
      review: {
        title: `${plan.due} ulangan untuk hari ini`,
        text: plan.deferred ? `Sisanya (${plan.deferred}) dibagi ke hari-hari berikutnya.` : "Mengulang sekarang membuatnya bertahan lebih lama.",
        action: button("Mulai mengulang", () => begin("review", first), "primary"),
      },
      lesson: {
        title: `${unit.title}${part}`,
        text: lesson?.new_items ? `${lesson.new_items} ungkapan baru, lalu langsung dipakai.` : "Tinggal dialognya.",
        action: button("Mulai pelajaran", () => begin("lesson", first), "primary"),
      },
      rest: {
        title: "Cukup untuk hari ini",
        text: lesson ? wait : `${wait} Unit berikutnya sedang dibuat.`,
        action: lesson ? button(`Lanjut: ${unit.title}${part}`, () => begin("lesson", first)) : null,
      },
    }[plan.next];
    const languages = h("select", { id: "language", change: () => choose(languages.value) },
      ...courses.filter((c, i) => courses.findIndex((o) => o.pack.tag === c.pack.tag) === i)
        .map((c) => h("option", { value: c.pack.tag, selected: c.pack.tag === tag }, c.pack.name)));
    main.replaceChildren(
      h("div", { class: "hero" }, h("div", { class: "wrap" },
        h("div", { class: "hero-top" },
          h("p", { class: "brand" }, "Speakster"),
          h("label", { for: "language" }, h("span", { class: "hidden" }, "Bahasa yang dipelajari"), languages)),
        h("p", { class: "greeting" }, foreign(pack, first.unit.items[0]!.text)),
        h("h1", { tabindex: "-1" }, say.title),
        h("p", {}, say.text),
        h("div", { class: "actions" }, say.action))),
      h("div", { class: "wrap below" },
        h("h2", {}, `Unit ini: ${unit.title}`),
        h("p", {}, "Setelah selesai: “", unit.goal, "”"),
        meter(met, unit.items.length, `${met} dari ${unit.items.length} ungkapan sudah dilatih`)));
  }

  function meter(value: number, total: number, label: string): HTMLElement {
    const fill = h("i");
    fill.style.width = `${(100 * value) / total}%`;
    return h("div", { class: "meter" }, h("div", { "aria-hidden": "true" }, fill), h("p", {}, label));
  }

  function progress(first: Course): void {
    const known: Known[] = JSON.parse(learner.progress(first.unit.language, now()));
    const groups: [Known["strength"], string, string][] = [
      ["lasting", "Tahan lama", "Diperkirakan masih kamu ingat sebulan lagi."],
      ["growing", "Mulai menempel", "Diulang setiap satu sampai empat minggu."],
      ["new", "Masih baru", "Diulang dalam beberapa hari."],
    ];
    const total = own().reduce((n, c) => n + c.unit.items.length, 0);
    main.replaceChildren(h("div", { class: "wrap page" },
      h("h1", { tabindex: "-1" }, `Kemajuan bahasa ${first.pack.name}`),
      meter(known.length, total, known.length ? `${known.length} dari ${total} ungkapan sudah dilatih` : "Belum ada ungkapan yang dilatih."),
      known.length ? null : h("div", { class: "actions" }, button("Ke pelajaran pertama", () => open("today"), "primary")),
      ...groups.flatMap(([strength, name, text]) => {
        const rows = known.filter((k) => k.strength === strength);
        if (!rows.length) return [];
        return [h("section", {},
          h("h2", {}, `${name} (${rows.length})`), h("p", {}, text),
          h("ul", { class: "rows" }, ...rows.map((k) => {
            const course = app.course(k.unit);
            const item = itemOf(course, k.item);
            return h("li", {},
              h("div", {}, foreign(course.pack, item.text), reading(item), h("small", {}, item.meaning)),
              h("span", { class: "when" }, inDays(k.due_in)),
              soundButton(clipOf(course, item), "Dengar", "sound small"));
          })))];
      })));
  }

  open("today", false); // nothing has changed yet, so the focus stays where it is
  document.body.dataset.ready = "true";
}

try {
  start();
} catch (error) {
  byId("failed").hidden = false;
  byId("failed-reason").textContent = String(error);
}
