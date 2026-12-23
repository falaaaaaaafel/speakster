import { hide_harakat } from "./pkg/core.js";
import type { Pack } from "./types.js";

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

export const display = { harakat: true, reading: true };

const shown = (text: string) => (display.harakat ? text : hide_harakat(text));

/** Text in the language being learned. */
export function foreign(pack: Pack, text: string): HTMLElement {
  return h("bdi", { lang: pack.tag, dir: pack.rtl ? "rtl" : "ltr", class: "foreign" }, shown(text));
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
