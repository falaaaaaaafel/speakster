import type { Learner } from "./pkg/core.js";
import { load } from "./art.js";
import { read, write } from "./store.js";
import { h, labelled } from "./ui.js";

const KEY = "speakster.traveller.v1";

type Body = "woman" | "man";
export interface Look {
  name: string;
  body: Body;
  skin: number;
  hair: number;
  clothes: string;
}

const HAIR: Record<Body, string[]> = {
  woman: ["Rambut pendek", "Rambut disanggul", "Rambut keriting", "Hijab"],
  man: ["Belah samping", "Rambut keriting", "Cukur habis", "Peci"],
};
const SKIN = ["Kuning langsat", "Sawo matang", "Cokelat tua"];
const FREE = ["travel", "shirt"];
export const CLOTHES: Record<string, string> = {
  travel: "Jaket dan batik parang", shirt: "Kemeja kawung", kebaya: "Kebaya modern", beskap: "Beskap modern", coat: "Mantel kota", songket: "Songket perayaan",
};

export const look: Look = { name: "", body: "woman", skin: 1, hair: 0, clothes: "travel" };

/** Returns whether a traveller has been made before. */
export function recallLook(): boolean {
  const saved = read(KEY);
  if (!saved) return false;
  try {
    const old = JSON.parse(saved) as Partial<Look>;
    if (old.body === "woman" || old.body === "man") look.body = old.body;
    look.name = String(old.name ?? "").slice(0, 24);
    look.skin = [0, 1, 2].includes(old.skin!) ? old.skin! : 1;
    look.hair = [0, 1, 2, 3].includes(old.hair!) ? old.hair! : 0;
    look.clothes = old.clothes! in CLOTHES ? old.clothes! : "travel";
  } catch { /* the default traveller */ }
  return true;
}
export const keepLook = () => write(KEY, JSON.stringify(look));

export const wardrobe = (learner: Learner, body = look.body) =>
  [...FREE, ...learner.keepsakes().filter((k) => k.startsWith(`${body}-`)).map((k) => k.slice(body.length + 1))];

/** Puts head and clothes together and adds the paper edge that every cut-out has. */
export async function dress({ body, skin, hair, clothes }: Look = look): Promise<HTMLCanvasElement> {
  const [head, outfit] = await Promise.all([load(`head-${body}-${skin}-${hair}`), load(`clothes-${body}-${clothes}-${skin}`)]);
  const [w, tall] = [outfit.naturalWidth, outfit.naturalHeight];
  const make = () => Object.assign(document.createElement("canvas"), { width: w, height: tall });
  const figure = make();
  const f = figure.getContext("2d")!;
  f.drawImage(outfit, 0, 0);
  f.drawImage(head, 0, 0, w, tall);
  const edge = make();
  const e = edge.getContext("2d")!;
  const wide = w * 0.013;
  for (let i = 0; i < 16; i++) e.drawImage(figure, Math.cos((i / 8) * Math.PI) * wide, Math.sin((i / 8) * Math.PI) * wide);
  e.globalCompositeOperation = "source-in";
  e.fillStyle = "#f8eeda";
  e.fillRect(0, 0, w, tall);
  e.globalCompositeOperation = "source-over";
  e.drawImage(figure, 0, 0);
  return edge;
}

/** A place in the page that always shows the current traveller. */
export function mirror(alt: string, kind = ""): { el: HTMLElement; draw(): void } {
  const el = h("div", { class: `mirror ${kind}`, ...(alt ? { role: "img", "aria-label": alt } : { "aria-hidden": "true" }) });
  let turn = 0;
  const draw = () => {
    const mine = ++turn;
    void dress().then((c) => {
      if (mine === turn) el.replaceChildren(c);
    }).catch(() => {});
  };
  draw();
  return { el, draw };
}

/** The page where the traveller is made or changed. */
export function dressingRoom(learner: Learner, first: boolean, done: () => void): HTMLElement {
  const glass = mirror("Pelancongmu", "tall");
  const name = h("input", { id: "name", type: "text", maxlength: "24", autocomplete: "given-name", value: look.name, input: () => (look.name = name.value.trim()) });
  const form = h("form", { class: "dresser", submit: (e) => {
    e.preventDefault();
    keepLook();
    done();
  } });

  const pick = <T extends string | number>(legend: string, key: "body" | "skin" | "hair" | "clothes", options: [T, string][], swatch?: (v: T) => string) =>
    h("fieldset", { class: `pick ${key}` }, h("legend", {}, legend), ...options.map(([value, text]) => {
      const input = h("input", { type: "radio", name: key, value: String(value), checked: look[key] === value, change: () => {
        Object.assign(look, { [key]: value });
        if (key === "body") {
          look.hair = 0;
          if (!wardrobe(learner).includes(look.clothes)) look.clothes = "travel";
          fill();
          form.querySelector<HTMLInputElement>(`[name="body"][value="${value}"]`)?.focus();
        }
        glass.draw();
      } });
      const chip = h("span", {}, text);
      if (swatch) chip.style.setProperty("--swatch", swatch(value));
      return h("label", {}, input, chip);
    }));

  const fill = () => form.replaceChildren(
    h("label", { class: "field", for: "name" }, "Nama di paspor", name),
    pick("Siapa yang berangkat", "body", [["woman", "Perempuan"], ["man", "Laki-laki"]]),
    pick("Warna kulit", "skin", SKIN.map((s, i) => [i, s]), (i) => ["#e3b184", "#b57a4c", "#7a4a2c"][i as number]!),
    pick("Rambut", "hair", HAIR[look.body].map((s, i) => [i, s])),
    pick("Pakaian", "clothes", wardrobe(learner).map((c) => [c, CLOTHES[c]!])),
    ...(first ? [] : [h("p", { class: "aside" }, "Pakaian lain ada di toko suvenir.")]),
    h("div", { class: "actions" }, h("button", { type: "submit", class: "primary" }, labelled(first ? "place" : "done", first ? "Berangkat" : "Pakai ini"))));
  fill();

  return h("div", { class: "wrap page make" },
    h("div", { class: "make-text" },
      h("h1", { tabindex: "-1" }, first ? "Siapkan pelancongmu" : "Ubah penampilan"),
      h("p", {}, first ? "Kamu datang ke kota baru dan belum bisa bahasanya. Semuanya di sini boleh dibiarkan, dan bisa diubah kapan saja." : "Pakaian yang kamu beli tersimpan di sini.")),
    glass.el, form);
}

export const coins = (n: number) => h("span", { class: "coins" }, h("img", { src: "img/world-coin.webp", alt: "", width: "28", height: "28" }), h("span", {}, String(n)), h("span", { class: "hidden" }, "koin"));
