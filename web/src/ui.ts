import { hide_harakat } from "./pkg/core.js";
import { ICONS } from "./icons.js";
import type { Line, Pack } from "./types.js";

type Child = Node | string | null;

/** Builds an element. Text is always set as text, never as markup. */
export function h<K extends keyof HTMLElementTagNameMap>(
  tag: K,
  attrs: Record<string, string | boolean | EventListener> = {},
  ...children: Child[]
): HTMLElementTagNameMap[K] {
  const el = document.createElement(tag);
  for (const [name, value] of Object.entries(attrs)) {
    if (typeof value === "function") el.addEventListener(name, value);
    else if (value === true) el.setAttribute(name, "");
    else if (value !== false) el.setAttribute(name, value);
  }
  el.append(...children.filter((c) => c !== null));
  return el;
}

export function byId(id: string): HTMLElement {
  const el = document.getElementById(id);
  if (!el) throw new Error(`missing #${id}`);
  return el;
}

export function button(label: string | Node, click: () => void, kind = ""): HTMLButtonElement {
  return h("button", { type: "button", class: kind, click }, label);
}

const SVG = "http://www.w3.org/2000/svg";
/** Drawings are decoration; the text next to them says the same. */
export function drawing(box: string, kind: string, ...paths: { d: string; [name: string]: string }[]): SVGSVGElement {
  const svg = document.createElementNS(SVG, "svg");
  svg.setAttribute("viewBox", box);
  svg.setAttribute("aria-hidden", "true");
  svg.setAttribute("class", kind);
  for (const attrs of paths) {
    const path = document.createElementNS(SVG, "path");
    for (const [name, value] of Object.entries(attrs)) path.setAttribute(name, value);
    svg.append(path);
  }
  return svg;
}

export function icon(name: keyof typeof ICONS): SVGSVGElement {
  const [soft, line] = ICONS[name];
  return drawing("0 0 256 256", "icon", { d: soft, class: "soft" }, { d: line });
}

/** Text with an icon in front of it. */
export function labelled(name: keyof typeof ICONS, text: string | Node): HTMLElement {
  return h("span", { class: "labelled" }, icon(name), h("span", {}, text));
}

export const display = { harakat: true, reading: true, motion: true };

const shown = (text: string) => (display.harakat ? text : hide_harakat(text));

/** Text in the language being learned. */
export function foreign(pack: Pack, text: string): HTMLElement {
  return h("bdi", { lang: pack.tag, dir: pack.rtl ? "rtl" : "ltr", class: "foreign" }, shown(text));
}

export function reading(line: Line): HTMLElement | null {
  return line.reading && display.reading ? h("small", { class: "reading" }, line.reading) : null;
}

const RUNS = /([\u0600-\u06ff]+(?:\s+[\u0600-\u06ff]+)*)|([\u3400-\u9fff]+)/g;

/** Indonesian text that quotes Arabic or Chinese. Each quote is isolated so word order holds. */
export function mixed(text: string): DocumentFragment {
  const out = document.createDocumentFragment();
  let last = 0;
  for (const m of text.matchAll(RUNS)) {
    out.append(text.slice(last, m.index));
    const arabic = m[1] !== undefined;
    out.append(
      h("bdi", { lang: arabic ? "ar" : "zh-CN", dir: arabic ? "rtl" : "ltr", class: "foreign" }, shown(m[0])),
    );
    last = m.index + m[0].length;
  }
  out.append(text.slice(last));
  return out;
}

/** Fusha or Levant, casual or formal. Neutral wording needs no label. */
export function variety(name: string): HTMLElement | null {
  return name.startsWith("netral") ? null : h("span", { class: "variety" }, name);
}

export function inDays(days: number): string {
  return days < 1 ? "hari ini" : days < 2 ? "besok" : `${Math.round(days)} hari lagi`;
}
