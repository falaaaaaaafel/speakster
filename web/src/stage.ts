import { image, moving, source } from "./art.js";
import { h } from "./ui.js";
import { mirror } from "./traveller.js";
import { worldOf } from "./worlds.js";

export type Face = "friendly" | "happy" | "listening" | "cheer" | "feast";
const LOOKS: Record<Face, string> = {
  friendly: "tersenyum ramah", happy: "tertawa senang", listening: "mendengarkan", cheer: "memberi semangat", feast: "memakai pakaian perayaan",
};
/** Lines may be spoken in moods that have no portrait of their own yet. */
export const faceOf = (mood: string | null): Face => (mood === "happy" || mood === "surprised" ? "happy" : "friendly");

/** A room with someone in it, built from layers that move apart when the visitor looks around. */
export class Stage {
  private readonly room = h("div", { class: "room" });
  private readonly person = h("div", { class: "person" });
  readonly front = h("div", { class: "front" });
  readonly el = h("div", { class: "stage" }, this.room, this.person, this.front,
    h("div", { class: "waves", "aria-hidden": "true" }, ...Array.from({ length: 5 }, () => h("i"))));
  private shown = "";

  constructor(private readonly language: string) {
    this.el.addEventListener("pointermove", (e) => {
      if (!moving()) return;
      const box = this.el.getBoundingClientRect();
      this.el.style.setProperty("--x", ((e.clientX - box.left) / box.width - 0.5).toFixed(3));
      this.el.style.setProperty("--y", ((e.clientY - box.top) / box.height - 0.5).toFixed(3));
    });
  }

  /** One of the four places. */
  at(place: string): this {
    if (this.room.dataset.at === place) return this;
    this.room.dataset.at = place;
    this.swap(this.room, image(`${this.language}-room-${place}`));
    return this;
  }

  /** A real photograph or painting instead of a room. */
  show(name: string, alt: string): void {
    this.room.dataset.at = name;
    this.swap(this.room, image(name, alt));
    this.nobody();
  }

  nobody(): void {
    this.shown = "";
    this.person.replaceChildren();
  }

  persona(face: Face): void {
    if (this.shown === face) return;
    this.shown = face;
    this.swap(this.person, image(`${this.language}-${face}`, `${worldOf(this.language).persona} ${LOOKS[face]}`));
  }

  traveller(): void {
    if (this.shown === "you") return;
    this.shown = "you";
    this.swap(this.person, mirror(`Kamu, dalam peran ${worldOf(this.language).learner}`, "you").el);
  }

  /** The new picture appears on top; the old one leaves when it can no longer be seen. */
  private swap(host: HTMLElement, next: HTMLElement): void {
    const old = [...host.children];
    old.forEach((o) => o.setAttribute("aria-hidden", "true"));
    host.append(next);
    const leave = () => old.forEach((o) => o.remove());
    if (moving() && old.length) setTimeout(leave, 320);
    else leave();
  }
}

/** Fetches what a session is about to show. */
export const prepare = (language: string, ...names: string[]) => names.forEach((n) => (new Image().src = source(`${language}-${n}`)));
