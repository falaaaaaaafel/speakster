import { has3d, image } from "./art.js";
import type { City, PinId } from "./city.js";
import type { Mission } from "./journey.js";
import { card, factCard, greeting } from "./place.js";
import type { App } from "./session.js";
import { dress, coins } from "./traveller.js";
import type { Course, Today } from "./types.js";
import { button, h, icon, inDays, labelled } from "./ui.js";
import { MISSIONS, type SpotId, worldOf } from "./worlds.js";

interface Doors {
  begin(purpose: "lesson" | "review"): void;
  enter(spot: SpotId): void;
  world(): void;
}

/** Where the traveller stands, and which cities have already sprung open. */
const standing = new Map<string, PinId>();
const opened = new Set<string>();
export const standAt = (language: string, spot: PinId) => standing.set(language, spot);

const SIGNS: Record<string, Parameters<typeof icon>[0]> = { a: "hello", b: "story", c: "talk", d: "voice", exam: "exam", shop: "shop", mail: "mail", persona: "wave" };
const STATES = { done: "Misi selesai. ", now: "Misi berikutnya. ", later: "" };

export function homeView(app: App, course: Course, plan: Today, missions: Mission[], doors: Doors): HTMLElement {
  const { unit } = course;
  const { language } = unit;
  const world = worldOf(language);
  const next = missions.find((m) => m.state === "now")?.id ?? null;
  const secrets = unit.place.secrets.map((s) => s.id);
  const found = new Set(app.learner.keepsakes());
  let city: City | null = null;
  let busy = false;

  /** Walks there first when there is a map to walk on. */
  const visit = async (id: PinId) => {
    if (busy) return;
    busy = true;
    if (city) await city.walk(id);
    busy = false;
    if (!el.isConnected) return;
    standAt(language, id);
    arrive(id);
  };
  const arrive = (id: PinId) => {
    if (id === "persona") {
      const where = next ? `Misi berikutnya ada ${world.spots[next].at}.` : `Misi di ${world.city} sudah selesai. Sampai ulangan berikutnya.`;
      return greeting(course, where);
    }
    if (id === "mail") {
      if (plan.due) return doors.begin("review");
      return void card([image(`${language}-mailbox`), h("h2", {}, "Kotak surat"), h("p", {}, plan.wait_days === null
        ? "Setiap kalimat yang sudah kamu latih akan datang lagi ke sini sebagai surat, tepat sebelum kamu lupa."
        : `Belum ada surat. Ulangan berikutnya datang ${inDays(plan.wait_days)}.`)]);
    }
    if (id === "sight-1" || id === "sight-2") return void factCard(`${language}-${id}`, `Bangunan terkenal di ${world.city}`, unit.place.sights[Number(id.at(-1)) - 1]!);
    if (id === "secret-1" || id === "secret-2") {
      const secret = unit.place.secrets[Number(id.at(-1)) - 1]!;
      app.learner.find(`${unit.id}-${secret.id}`, app.now());
      app.save();
      pins.get(id)!.dataset.state = "done";
      return void factCard(`${language}-thing-${secret.id}`, "Rahasia kota, masuk ke paspormu", secret);
    }
    doors.enter(id);
  };

  const pins = new Map<PinId, HTMLElement>();
  const pin = (id: PinId, name: string, kind: string, state: keyof typeof STATES | "" = "") => {
    const picture = kind === "spot" ? h("img", { src: `img/${language}-${id}.webp`, alt: "", loading: "lazy" }) : null;
    const b = h("button", { type: "button", class: `pin ${kind}`, click: () => void visit(id) },
      picture, SIGNS[id] ? icon(state === "done" ? "done" : SIGNS[id]) : icon(kind === "secret" ? "secret" : "sight"),
      h("span", { class: "name" }, state ? h("span", { class: "hidden" }, STATES[state]) : null, name));
    if (state) b.dataset.state = state;
    b.addEventListener("focus", () => b.matches(":focus-visible") && city?.look(id));
    pins.set(id, b);
    return h("li", {}, b);
  };
  const stateOf = (id: string) => missions.find((m) => m.id === id)?.state ?? "";
  const list = h("ul", { class: "pins", "aria-label": `Tempat di ${world.city}` },
    ...MISSIONS.map((id) => pin(id, world.spots[id].name, "spot", stateOf(id))),
    pin("mail", plan.due ? `${plan.due} surat ulangan` : "Kotak surat", "small", plan.due ? "now" : ""),
    pin("exam", world.spots.exam.name, "spot"),
    pin("shop", world.spots.shop.name, "spot"),
    pin("persona", world.persona, "small"),
    ...unit.place.sights.map((s, i) => pin(`sight-${i + 1}` as PinId, s.name, "sight")),
    ...unit.place.secrets.map((s, i) => pin(`secret-${i + 1}` as PinId, `Rahasia ${i + 1}`, "secret", found.has(`${unit.id}-${s.id}`) ? "done" : "")));

  const { lesson } = plan;
  const part = lesson && lesson.parts > 1 ? `, bagian ${lesson.part} dari ${lesson.parts}` : "";
  const wait = plan.wait_days === null ? "" : `Ulangan berikutnya ${inDays(plan.wait_days)}.`;
  const place = next ? world.spots[next] : null;
  const say = {
    review: { title: `${plan.due} ulangan untuk hari ini`, text: plan.deferred ? `Suratnya menunggu di kotak surat. ${plan.deferred} lagi dibagi ke hari berikutnya.` : "Suratnya menunggu di kotak surat.", to: "mail" as PinId, go: "Ke kotak surat", learn: "review" as const },
    lesson: { title: `${unit.title}${part}`, text: place ? `${place.text}` : "", to: next as PinId, go: `Ke ${place?.name ?? "misi"}`, learn: "lesson" as const },
    rest: { title: "Cukup untuk hari ini", text: lesson ? wait : `${wait} Unit berikutnya sedang dibuat.`, to: next as PinId | null, go: `Lanjut ke ${place?.name ?? "misi"}`, learn: lesson ? ("lesson" as const) : null },
  }[plan.next];

  const hour = new Date().getHours();
  const night = hour >= 19 || hour < 5;
  const map = h("div", { class: "map3d", hidden: true });
  const dock = h("div", { class: "dock" },
    h("h1", { tabindex: "-1" }, say.title),
    say.text ? h("p", {}, say.text) : null,
    h("div", { class: "actions" },
      say.to ? button(labelled("place", say.go), () => void visit(say.to!), "primary") : null,
      say.learn ? button(labelled("play", "Langsung belajar"), () => doors.begin(say.learn!)) : null));
  const el = h("div", { class: "city", "data-air": world.air },
    h("div", { class: "flat" }, image(`${language}-back`, world.scene)),
    map, list,
    h("header", { class: "hud" },
      button(labelled("globe", "Peta dunia"), doors.world, "quiet wide"),
      h("p", { class: "where" }, h("strong", {}, world.city), h("small", {}, night ? "malam hari" : world.hour)),
      coins(app.learner.coins())),
    h("div", { class: "tools", hidden: true },
      h("button", { type: "button", class: "quiet", "aria-label": "Perbesar peta", click: () => city?.zoom(0.72) }, icon("plus")),
      h("button", { type: "button", class: "quiet", "aria-label": "Perkecil peta", click: () => city?.zoom(1.4) }, icon("minus")),
      h("button", { type: "button", class: "quiet", "aria-label": "Putar peta", click: () => city?.turn() }, icon("turn"))),
    dock);

  const { sky } = world.light;
  el.style.setProperty("--sky", night ? "linear-gradient(#0d1536, #22306a 60%, #3a2f5c)" : `linear-gradient(${sky[0]}, ${sky[1]} 55%, ${sky[2]})`);

  if (has3d()) void (async () => {
    try {
      const [{ openCity }, traveller] = await Promise.all([import("./city.js"), dress()]);
      if (!el.isConnected) return;
      map.hidden = false;
      map.addEventListener("lost", () => {
        city = null;
        delete el.dataset.map;
      });
      city = await openCity(map, {
        language, pins, secrets, next, traveller, night, from: standing.get(language) ?? null, fresh: !opened.has(language),
        covered: () => {
          const box = dock.getBoundingClientRect();
          const beside = innerWidth >= 900;
          return { top: 64, bottom: beside ? 0 : innerHeight - box.top - (innerHeight - map.getBoundingClientRect().bottom), left: beside ? box.right : 0 };
        },
        pick: (id) => pins.get(id)?.click(),
      });
      if (!el.isConnected) return city.close();
      opened.add(language);
      el.dataset.map = "on";
      el.querySelector<HTMLElement>(".tools")!.hidden = false;
    } catch (error) {
      console.warn("no 3D map", error);
      map.hidden = true;
    }
  })();
  return el;
}
