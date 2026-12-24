import type { Learner } from "./pkg/core.js";
import { moving } from "./art.js";
import type { Course, Item, Stop } from "./types.js";
import { drawing, h } from "./ui.js";
import { MISSIONS, type World } from "./worlds.js";

export type MissionId = (typeof MISSIONS)[number];
export const stopsOf = (learner: Learner, language: string): Stop[] => JSON.parse(learner.journey(language));

/** Day on which the whole unit was finished, or `null` while something is open. */
export function finishedOn(stops: Stop[], unit: string): number | null {
  const days = stops.filter((s) => s.unit === unit).map((s) => s.finished);
  return days.some((d) => d === null) ? null : Math.max(...(days as number[]));
}

export interface Mission {
  id: MissionId;
  stop: Stop;
  state: "done" | "now" | "later";
  /** Sentences that are learned here. */
  items: Item[];
}

/** Sentences are learned in the first and third place, the story waits in the second, the talk in the fourth. */
export function missionsOf(learner: Learner, { unit }: Course): Mission[] {
  const own = stopsOf(learner, unit.language).filter((s) => s.unit === unit.id);
  const next = own.findIndex((s) => s.finished === null);
  let taught = 0;
  let parts = 0;
  return own.map((stop, i) => {
    const id = stop.kind === "story" ? "b" : stop.kind === "dialog" ? "d" : parts++ ? "c" : "a";
    const items = stop.kind === "sentences" ? unit.items.slice(taught, (taught += stop.total)) : [];
    return { id, stop, items, state: stop.finished !== null ? "done" : i === next ? "now" : "later" };
  });
}

const onDate = (day: number) =>
  new Date(day * 86_400_000).toLocaleDateString("id-ID", { day: "numeric", month: "short", year: "numeric", timeZone: "UTC" });

/** Passport stamp of a city. Without a date it is only an outline to look forward to. */
export function stamp(world: World, day: number | null): HTMLElement {
  const { path, tilt } = world.stamp;
  const svg = drawing("0 0 120 80", "", { d: path }, { d: path, transform: "translate(6 4) scale(.9)" }, { d: "M22 58q5-4 10 0t10 0 10 0 10 0 10 0 10 0 10 0 6 0" });
  for (const [y, size, text] of [[40, 17, world.city], [52, 8.5, day === null ? "" : onDate(day)]] as const) {
    const t = document.createElementNS(svg.namespaceURI, "text") as SVGTextElement;
    for (const [name, value] of Object.entries({ x: 60, y, "font-size": size, "text-anchor": "middle" })) t.setAttribute(name, String(value));
    t.textContent = text;
    svg.append(t);
  }
  const el = h("div", { class: `stamp ${day === null ? "blank" : ""}` }, svg,
    h("span", { class: "hidden" }, day === null ? `${world.city}: belum ada stempel` : `${world.city}: stempel ${onDate(day)}`));
  el.style.setProperty("--tilt", `${tilt}deg`);
  return el;
}

/** Leaves and petals of the city, once, when a session ends. */
export function celebrate(world: World): HTMLElement | null {
  if (!moving()) return null;
  const between = (low: number, high: number) => Math.round(low + Math.random() * (high - low));
  return h("div", { class: "petals", "aria-hidden": "true" }, ...Array.from({ length: 18 }, (_, i) => {
    const petal = h("i", {}, drawing("0 0 20 24", "", { d: world.petal }));
    petal.style.cssText = `--x:${between(i * 5.5, i * 5.5 + 5)}%;--wait:${between(0, 1100)}ms;--sway:${between(-70, 70)}px;--turn:${between(200, 760)}deg;--size:${between(14, 28)}px`;
    return petal;
  }));
}
