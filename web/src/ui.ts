import { hide_harakat } from "./pkg/core.js";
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

export function button(label: Child, click: () => void, kind = ""): HTMLButtonElement {
  return h("button", { type: "button", class: kind, click }, label);
}

const SHAPES = {
  sound: "M4 9v6h4l5 4V5L8 9H4zm12.5 3a4 4 0 0 0-2-3.5v7a4 4 0 0 0 2-3.5zm-2-7.7v2.1a6 6 0 0 1 0 11.2v2.1a8 8 0 0 0 0-15.4z",
  close: "M6.4 5 5 6.4l5.6 5.6L5 17.6 6.4 19l5.6-5.6 5.6 5.6 1.4-1.4-5.6-5.6L19 6.4 17.6 5 12 10.6z",
};
export function icon(name: keyof typeof SHAPES): SVGSVGElement {
  const svg = document.createElementNS("http://www.w3.org/2000/svg", "svg");
  svg.setAttribute("viewBox", "0 0 24 24");
  svg.setAttribute("aria-hidden", "true");
  const path = document.createElementNS("http://www.w3.org/2000/svg", "path");
  path.setAttribute("d", SHAPES[name]);
  svg.append(path);
  return svg;
}

export const display = { harakat: true, reading: true };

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
