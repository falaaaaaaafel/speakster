import { image } from "./art.js";
import type { Mission, MissionId } from "./journey.js";
import { silence, play, soundButton, type Clip } from "./sound.js";
import { faceOf, Stage } from "./stage.js";
import { CLOTHES, coins, keepLook, look } from "./traveller.js";
import type { Course, Fact, Thing } from "./types.js";
import { button, foreign, h, icon, labelled, mixed, reading } from "./ui.js";
import { worldOf } from "./worlds.js";
import type { App } from "./session.js";

/** Room on top, text below. Lessons and places share this frame. */
export function frame(stage: Stage, top: (Node | null)[], sheet: HTMLElement, kind: string): HTMLElement {
  return h("div", { class: "session", "data-screen": kind }, stage.el, h("div", { class: "session-top" }, ...top), sheet);
}
export const backButton = (label: string, go: () => void) => h("button", { type: "button", class: "quiet", "aria-label": label, click: go }, icon("back"));

function show(app: App, view: HTMLElement): void {
  silence();
  app.view.replaceChildren(view);
  view.querySelector<HTMLElement>("h1")?.focus({ preventScroll: true });
  scrollTo(0, 0);
}

const thingClip = (course: Course, thing: Thing): Clip =>
  ({ course, line: `object-${thing.id}`, text: thing.text, ...(course.unit.items[0] ? { variety: course.unit.items[0].variety } : {}) });

/** Things in the room say their own name. Nothing is asked or counted. */
function things(course: Course, id: MissionId): HTMLElement[] {
  const { pack, unit } = course;
  return worldOf(unit.language).things[id].flatMap(([name, x, y]) => {
    const thing = unit.place.objects.find((o) => o.id === name);
    if (!thing) return [];
    const tag = h("span", { class: "tag" }, foreign(pack, thing.text), reading(thing), h("small", {}, thing.meaning));
    const el = h("button", { type: "button", class: "thing", "aria-expanded": "false", click: () => {
      el.setAttribute("aria-expanded", "true");
      void play(thingClip(course, thing));
    } }, image(`${unit.language}-thing-${name}`), h("span", { class: "hidden" }, `Benda: ${thing.meaning}. `), tag);
    el.style.left = `${x}%`;
    el.style.top = `${y}%`;
    return [el];
  });
}

/** What the learner will be able to say, or do, after this place. */
export function promise(course: Course, mission: Mission): HTMLElement {
  if (mission.id === "b") return h("p", {}, "Kisah budaya: “", course.unit.story.title, "”");
  if (mission.id === "d") return h("p", {}, `Mengobrol dengan ${worldOf(course.unit.language).persona}. Kamu memilih sendiri jawabannya.`);
  return h("ul", { class: "phrases" }, ...mission.items.map((i) => h("li", {}, i.meaning)));
}

interface Doors {
  /** Leaves for the map. */
  leave(): void;
  begin(): void;
  reread(): void;
}

export function placeView(app: App, course: Course, missions: Mission[], id: MissionId, doors: Doors): void {
  const { unit } = course;
  const world = worldOf(unit.language);
  const spot = world.spots[id];
  const mission = missions.find((m) => m.id === id);
  const stage = new Stage(unit.language).at(id);
  const here = mission?.state === "now";
  if (here) stage.persona(faceOf("friendly"));
  stage.front.append(...things(course, id));
  const before = mission && missions[missions.indexOf(mission) - 1];
  const actions = h("div", { class: "actions" },
    here ? button(labelled("play", "Mulai misi"), doors.begin, "primary") : null,
    mission?.state === "done" && id === "b" ? button(labelled("story", "Baca lagi kisahnya"), doors.reread) : null,
    button("Kembali ke kota", doors.leave, here ? "" : mission?.state === "done" && id === "b" ? "" : "primary"));
  show(app, frame(stage, [backButton("Kembali ke kota", doors.leave)], h("div", { class: "sheet" }, h("div", { class: "screen" },
    h("p", { class: "kicker" }, world.city),
    h("h1", { tabindex: "-1" }, spot.name),
    h("p", {}, spot.text),
    mission ? h("section", { class: "quest" },
      h("h2", {}, { now: "Misimu di sini", done: "Misi di sini selesai", later: "Misi berikutnya di sini" }[mission.state]),
      promise(course, mission),
      mission.state === "later" && before ? h("p", { class: "aside" }, `Terbuka setelah misi ${world.spots[before.id].at}.`) : null) : null,
    h("p", { class: "aside" }, "Ketuk benda di ruangan untuk mendengar namanya."),
    actions)), "place"));
}

const PARTS = [["sound", "Menyimak"], ["story", "Membaca"], ["write", "Menulis"], ["talk", "Berbicara"]] as const;

export function examView(app: App, course: Course, leave: () => void): void {
  const { language, level } = course.unit;
  const world = worldOf(language);
  show(app, h("div", { class: "wrap page exam" },
    backButton("Kembali ke kota", leave),
    image(`${language}-exam`, "", "facade"),
    h("h1", { tabindex: "-1" }, `Gedung ujian ${level}`),
    h("p", {}, "Di sini kamu berlatih menghadapi ujian resmi: ada batas waktu, dan susunannya mengikuti ujian aslinya. Soalnya kami buat sendiri."),
    h("ul", { class: "parts" }, ...PARTS.map(([sign, name]) => h("li", {}, labelled(sign, name)))),
    h("p", {}, "Setelah selesai, kamu melihat bagian yang masih lemah dan misi mana yang memperbaikinya."),
    h("section", { class: "quest" }, h("h2", {}, "Belum dibuka"),
      h("p", {}, `Gedung ini terbuka setelah semua unit ${level} jadi. Baru unit pertama yang bisa dimainkan sekarang.`),
      h("p", { class: "aside" }, `Ujian resmi yang dituju di kota ini: ${world.exams}. Speakster tidak berafiliasi dengan penyelenggaranya.`)),
    h("div", { class: "actions" }, button("Kembali ke kota", leave, "primary"))));
}

const WARES: Record<string, string> = {
  "french-scarf": "Syal sutra", "french-praline": "Kue praline", "english-globe": "Bola salju", "english-cap": "Topi", "german-bear": "Beruang kecil",
  "german-mug": "Cangkir keramik", "arabic-cup": "Cangkir kopi", "arabic-box": "Kotak bertatah", "mandarin-fan": "Kipas sutra", "mandarin-lantern": "Lampion",
};
export const wareName = (id: string) => WARES[id] ?? CLOTHES[id.split("-")[1]!] ?? id;
const warePicture = (id: string) => {
  const [group, name] = id.split("-") as [string, string];
  return id in WARES ? image(`${group}-thing-${name}`) : image(`clothes-${group}-${name}-${look.skin}`, "", "garment");
};

export function shopView(app: App, course: Course, leave: () => void): void {
  const { language } = course.unit;
  const { learner } = app;
  const said = h("p", { class: "said", role: "status" });
  const list = h("ul", { class: "wares" });
  const purse = h("p", { class: "purse" });
  const stock = (JSON.parse(learner.shop()) as [string, number][]).filter(([id]) => id.startsWith(`${language}-`) || id.startsWith(`${look.body}-`));

  const fill = () => {
    const have = learner.coins();
    const mine = new Set(learner.keepsakes());
    purse.replaceChildren(coins(have));
    list.replaceChildren(...stock.map(([id, price]) => {
      const name = wareName(id);
      const clothes = id.startsWith(`${look.body}-`) ? id.split("-")[1]! : null;
      const worn = clothes !== null && look.clothes === clothes;
      const buy = button(h("span", { class: "labelled" }, h("span", {}, "Beli"), coins(price)), () => {
        learner.buy(id, app.now());
        app.save();
        said.textContent = `${name} sekarang milikmu.`;
        fill();
      });
      buy.setAttribute("aria-label", `Beli ${name}, ${price} koin`);
      const wear = clothes === null || worn ? null : button("Pakai", () => {
        look.clothes = clothes;
        keepLook();
        said.textContent = `Pelancongmu memakai ${name}.`;
        fill();
      });
      return h("li", {}, warePicture(id), h("strong", {}, name),
        mine.has(id) ? wear ?? h("small", {}, worn ? "Sedang dipakai" : "Milikmu")
          : have >= price ? buy : h("small", { class: "short" }, h("span", { class: "hidden" }, "Harga "), coins(price), `kurang ${price - have}`));
    }));
  };
  fill();
  show(app, h("div", { class: "wrap page shop" },
    backButton("Kembali ke kota", leave),
    h("h1", { tabindex: "-1" }, "Toko suvenir"),
    h("p", {}, worldOf(language).spots.shop.text, " Satu jawaban benar tanpa bantuan memberimu satu koin. Koin tidak dijual."),
    purse, said, list,
    h("div", { class: "actions" }, button("Kembali ke kota", leave, "primary"))));
}

/** A small card over the map. The browser keeps the focus inside and returns it afterwards. */
export function card(children: (Node | null)[], closed?: () => void): HTMLDialogElement {
  const box = h("dialog", { class: "card" }, ...children, h("div", { class: "actions" }, button("Tutup", () => box.close(), "primary")));
  box.addEventListener("click", (e) => e.target === box && box.close());
  box.addEventListener("close", () => {
    silence();
    box.remove();
    closed?.();
  });
  document.body.append(box);
  box.showModal();
  return box;
}

const links = (fact: Fact) => h("p", { class: "aside" }, "Sumber: ", ...fact.sources.flatMap((s, i) => [i ? ", " : "", h("a", { href: s.url, target: "_blank", rel: "noopener" }, s.name)]));

export const factCard = (picture: string, kind: string, fact: Fact) => card([
  image(picture, ""), h("p", { class: "kicker" }, kind), h("h2", {}, fact.name), h("p", {}, mixed(fact.text)), links(fact),
]);

/** The persona greets with the first sentence of the unit. */
export function greeting(course: Course, where: string): void {
  const { pack, unit } = course;
  const world = worldOf(unit.language);
  const item = unit.items[0]!;
  const clip: Clip = { course, line: item.id, text: item.text, variety: item.variety };
  card([
    image(`${unit.language}-happy`, `${world.persona} tertawa senang`),
    h("h2", { class: "word" }, foreign(pack, item.text)), reading(item),
    h("p", {}, look.name ? h("span", {}, "Halo, ", h("bdi", {}, look.name), "! ") : "Halo! ", where),
    soundButton(clip),
  ]);
  void play(clip);
}
