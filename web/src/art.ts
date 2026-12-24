import { display, h } from "./ui.js";

const calm = matchMedia("(prefers-reduced-motion: reduce)");
export const moving = () => display.motion && !calm.matches;

export const source = (name: string) => `img/${name}.webp`;

export async function load(name: string): Promise<HTMLImageElement> {
  const image = new Image();
  image.src = source(name);
  await image.decode();
  return image;
}

/** Empty `alt` marks decoration. */
export function image(name: string, alt = "", kind = ""): HTMLImageElement {
  return h("img", { src: source(name), alt, class: kind, decoding: "async", draggable: "false" });
}

let able: boolean | undefined;
export function has3d(): boolean {
  if (able === undefined) {
    const context = document.createElement("canvas").getContext("webgl2");
    able = context !== null;
    context?.getExtension("WEBGL_lose_context")?.loseContext();
  }
  return able;
}

/** Cards lean towards the mouse. Touch has no hover, so nothing leans there. */
export function lean<T extends HTMLElement>(el: T, degrees = 5): T {
  el.classList.add("lean");
  el.addEventListener("pointermove", (e) => {
    if (e.pointerType !== "mouse" || !moving()) return;
    const box = el.getBoundingClientRect();
    el.style.setProperty("--lean-y", `${((e.clientX - box.left) / box.width - 0.5) * 2 * degrees}deg`);
    el.style.setProperty("--lean-x", `${(0.5 - (e.clientY - box.top) / box.height) * 2 * degrees}deg`);
  });
  el.addEventListener("pointerleave", () => {
    el.style.removeProperty("--lean-x");
    el.style.removeProperty("--lean-y");
  });
  return el;
}
