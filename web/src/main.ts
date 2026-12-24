import { Learner, initSync } from "./pkg/core.js";
import recorded from "./pkg/audio.js";
import courses from "./pkg/units.js";
import wasm from "./pkg/wasm.js";
import { has3d, image, lean, moving } from "./art.js";
import { homeView, standAt } from "./home.js";
import { finishedOn, missionsOf, stamp, stopsOf } from "./journey.js";
import { ambience, music } from "./music.js";
import { examView, placeView, shopView, wareName } from "./place.js";
import { clipOf, itemOf, readStory, runSession, type App } from "./session.js";
import { settingsView } from "./settings.js";
import { silence, sound, soundButton } from "./sound.js";
import { read, write } from "./store.js";
import { coins, dressingRoom, look, mirror, recallLook } from "./traveller.js";
import type { Course, Known, Today } from "./types.js";
import { button, byId, display, foreign, h, inDays, labelled, reading } from "./ui.js";
import { ORDER, type SpotId, worldOf } from "./worlds.js";

const LOG = "speakster.log.v1";
const LANG = "speakster.lang.v1";
const SETTINGS = "speakster.settings.v1";

/** Days on the learner's own clock, so that a new day starts at their midnight. */
const now = () => (Date.now() - new Date().getTimezoneOffset() * 60_000) / 86_400_000;

const VIEWS = { today: ["map", "Kota"], progress: ["book", "Paspor"], settings: ["settings", "Pengaturan"] } as const;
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
  try {
    const saved = JSON.parse(read(SETTINGS) || "{}");
    Object.assign(sound, saved.sound);
    Object.assign(display, saved.display);
    Object.assign(music, saved.music);
  } catch { /* defaults */ }
  let made = recallLook();

  const main = byId("view");
  const nav = byId("nav");
  let tag = read(LANG);
  const own = () => courses.filter((c) => c.pack.tag === tag);

  /** The first unit of every language, from dawn to the blue hour. */
  const languages = ORDER.map((language) => courses.find((c) => c.unit.language === language)!);
  const still = () => (document.body.dataset.motion = moving() ? "on" : "off");
  matchMedia("(prefers-reduced-motion: reduce)").addEventListener("change", still);
  still();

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

  for (const [view, [sign, name]] of Object.entries(VIEWS)) nav.append(button(labelled(sign, name), () => open(view as View)));

  /** `inside` hides the menu: lessons and rooms have their own way back. */
  function dressPage(view: string, language: string | null, inside = false): void {
    silence();
    document.body.dataset.view = view;
    if (language) document.documentElement.dataset.world = language;
    else delete document.documentElement.dataset.world;
    nav.hidden = inside || !language;
    [...nav.children].forEach((b, i) => {
      if (Object.keys(VIEWS)[i] === view) b.setAttribute("aria-current", "page");
      else b.removeAttribute("aria-current");
    });
    ambience(view === "today" ? language : null);
  }
  function put(view: HTMLElement, move = true): void {
    main.replaceChildren(view);
    if (move) main.querySelector<HTMLElement>("h1")?.focus({ preventScroll: true });
    scrollTo(0, 0);
  }

  function open(view: View, move = true): void {
    const first = own()[0];
    if (!first) return globe(move);
    if (!made) return dressing(true, move);
    dressPage(view, first.unit.language);
    if (view === "today") put(city(first), move);
    else if (view === "progress") put(passport(first), move);
    else put(settingsView({
      pack: first.pack,
      photos: courses.map((c) => c.unit.story.photo).filter((p) => p !== null),
      changed: () => {
        write(SETTINGS, JSON.stringify({ sound, display, music }));
        still();
      },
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
    }), move);
  }

  function choose(next: string): void {
    tag = next;
    write(LANG, next);
    open("today");
  }

  /** The world, to choose a city. */
  function globe(move = true): void {
    dressPage("welcome", null);
    let travel: ((language: string) => Promise<void>) | null = null;
    let leaving = false;
    const pins = new Map<string, HTMLElement>();
    const list = h("ul", { class: "cities" }, ...languages.map(({ pack, unit }) => {
      const world = worldOf(unit.language);
      const go = async () => {
        if (leaving) return;
        leaving = true;
        if (travel && moving()) await travel(unit.language);
        if (list.isConnected) choose(pack.tag);
      };
      const flag = h("span", { class: "flag", "data-city": unit.language, "aria-hidden": "true" }, world.city);
      flag.addEventListener("click", () => void go());
      pins.set(unit.language, flag);
      return h("li", { "data-world": unit.language }, lean(h("button", { type: "button", click: () => void go(), "aria-current": pack.tag === tag ? "true" : false },
        image(`${unit.language}-back`),
        h("span", { class: "city-name" }, h("strong", {}, pack.name), h("small", {}, `${world.city} ${world.hour}`), foreign(pack, unit.items[0]!.text)))));
    }));
    const ball = h("div", { class: "ball", hidden: !has3d() }, ...pins.values());
    put(h("div", { class: "welcome" },
      h("div", { class: "intro wrap" },
        h("p", { class: "brand" }, "Speakster"),
        h("h1", { tabindex: "-1" }, "Mau belajar bahasa apa?"),
        h("p", {}, "Pilih kota tujuanmu. Kamu datang tanpa bisa bahasanya, lalu pelan-pelan hidup di sana.")),
      ball, list,
      h("p", { class: "wrap made" }, "Lukisan di aplikasi ini dibuat dengan AI. Orang-orangnya tidak benar-benar ada.")), move);
    if (has3d()) void import("./globe.js").then(async ({ openGlobe }) => {
      if (ball.isConnected) ({ travel } = await openGlobe(ball, pins));
    }).catch(() => (ball.hidden = true));
  }

  function dressing(first: boolean, move = true): void {
    const course = own()[0]!;
    dressPage("dressing", course.unit.language, true);
    put(dressingRoom(learner, first, () => {
      made = true;
      open(first ? "today" : "progress");
    }), move);
  }

  function begin(purpose: "lesson" | "review", course: Course): void {
    if (!learner.start(course.unit.language, purpose, now())) return open("today");
    dressPage("session", course.unit.language, true);
    runSession(app, course.unit.language);
  }

  function city(first: Course): HTMLElement {
    const { language } = first.unit;
    const plan: Today = JSON.parse(learner.today(language, now()));
    const course = app.course(plan.lesson?.unit ?? own().at(-1)!.unit.id);
    const missions = missionsOf(learner, course);
    const enter = (spot: SpotId) => {
      standAt(language, spot);
      dressPage("place", language, true);
      if (spot === "exam") return examView(app, course, app.home);
      if (spot === "shop") return shopView(app, course, app.home);
      placeView(app, course, missions, spot, {
        leave: app.home,
        begin: () => begin("lesson", first),
        reread: () => readStory(app, course),
      });
    };
    return homeView(app, course, plan, missions, { begin: (purpose) => begin(purpose, first), enter, world: () => globe() });
  }

  function meter(value: number, total: number, label: string): HTMLElement {
    const fill = h("i");
    fill.style.width = `${(100 * value) / total}%`;
    return h("div", { class: "meter" }, h("div", { "aria-hidden": "true" }, fill), h("p", {}, label));
  }

  function passport(first: Course): HTMLElement {
    const known: Known[] = JSON.parse(learner.progress(first.unit.language, now()));
    const groups: [Known["strength"], string, string][] = [
      ["lasting", "Tahan lama", "Diperkirakan masih kamu ingat sebulan lagi."],
      ["growing", "Mulai menempel", "Diulang setiap satu sampai empat minggu."],
      ["new", "Masih baru", "Diulang dalam beberapa hari."],
    ];
    const total = own().reduce((n, c) => n + c.unit.items.length, 0);
    const mine = learner.keepsakes();
    const kept = [
      ...mine.filter((id) => ORDER.includes(id.split("-")[0]!)).map((id) => ({ picture: id.replace("-", "-thing-"), name: wareName(id), text: "Suvenir" })),
      ...courses.flatMap((c) => c.unit.place.secrets.filter((s) => mine.includes(`${c.unit.id}-${s.id}`))
        .map((s) => ({ picture: `${c.unit.language}-thing-${s.id}`, name: s.name, text: `Rahasia ${worldOf(c.unit.language).city}` }))),
    ];
    return h("div", { class: "wrap page" },
      h("h1", { tabindex: "-1" }, "Paspor"),
      h("section", { class: "identity" }, mirror("Pelancongmu", "bust").el,
        h("div", {}, h("dl", {},
          h("dt", {}, "Nama"), h("dd", {}, h("bdi", {}, look.name || "Pelancong")),
          h("dt", {}, "Sedang belajar"), h("dd", {}, `Bahasa ${first.pack.name}`),
          h("dt", {}, "Koin"), h("dd", {}, coins(learner.coins()))),
        button(labelled("shirt", "Ubah penampilan"), () => dressing(false)))),
      h("section", {}, h("h2", {}, "Stempel"), h("p", {}, "Satu stempel untuk setiap unit pertama yang selesai."),
        h("ul", { class: "passport" }, ...languages.map(({ unit }) =>
          h("li", { "data-world": unit.language }, stamp(worldOf(unit.language), finishedOn(stopsOf(learner, unit.language), unit.id)))))),
      h("section", {}, h("h2", {}, "Koleksi"),
        kept.length ? h("ul", { class: "wares small" }, ...kept.map((k) => h("li", {}, image(k.picture), h("strong", {}, k.name), h("small", {}, k.text))))
          : h("p", {}, "Masih kosong. Setiap kota menyimpan dua rahasia, dan toko suvenirnya menerima koin dari jawabanmu.")),
      h("section", {}, h("h2", {}, `Bahasa ${first.pack.name}`),
        meter(known.length, total, known.length ? `${known.length} dari ${total} ungkapan sudah dilatih` : "Belum ada ungkapan yang dilatih."),
        known.length ? null : h("div", { class: "actions" }, button("Ke misi pertama", () => open("today"), "primary"))),
      ...groups.flatMap(([strength, name, text]) => {
        const rows = known.filter((k) => k.strength === strength);
        if (!rows.length) return [];
        return [h("section", {},
          h("h2", {}, labelled(strength, `${name} (${rows.length})`)), h("p", {}, text),
          h("ul", { class: "rows" }, ...rows.map((k) => {
            const course = app.course(k.unit);
            const item = itemOf(course, k.item);
            return h("li", {},
              h("div", {}, foreign(course.pack, item.text), reading(item), h("small", {}, item.meaning)),
              h("span", { class: "when" }, inDays(k.due_in)),
              soundButton(clipOf(course, item), "Dengar", "sound small"));
          })))];
      }));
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
