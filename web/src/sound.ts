import recorded from "./pkg/audio.js";
import type { Course, Pack } from "./types.js";
import { h, icon } from "./ui.js";

/** `auto` plays lines as they appear; `natural` prefers the speed they were spoken at. */
export const sound = { auto: true, natural: false };

const files = new Set(recorded);
const player = new Audio();
let stop = () => {};

const deviceVoices = () => ("speechSynthesis" in window ? speechSynthesis.getVoices() : []);
const norm = (tag: string) => tag.replace("_", "-").toLowerCase();

/** A dialect only matches its own voices, so Levantine is never read by a Fusha voice. */
function findVoice(pack: Pack, variety: string): SpeechSynthesisVoice | undefined {
  const own = pack.voices.find(([name]) => name === variety) ?? pack.voices.find(([name]) => name === "");
  for (const tag of own?.[1] ?? []) {
    const voice = deviceVoices().find((v) => norm(v.lang) === norm(tag));
    if (voice) return voice;
  }
  return undefined;
}

export interface Clip {
  course: Course;
  /** Item id, `object-<thing>`, or `dialog-<turn>` and `dialog-<turn>-<reply>`. */
  line: string;
  text: string;
  variety?: string;
}

export const source = (name: string) => `audio/${name}.mp3`;
const path = (clip: Clip) => `${clip.course.unit.id}/${clip.line}`;

export function canPlay(clip: Clip): boolean {
  return files.has(path(clip)) || findVoice(clip.course.pack, clip.variety ?? "") !== undefined;
}

/** Plays a recording, or the device voice where there is none. Resolves when it ends or fails. */
export function play(clip: Clip, natural = sound.natural): Promise<void> {
  stop();
  return new Promise((resolve) => {
    document.body.dataset.sound = "on";
    const done = () => {
      stop = () => {};
      delete document.body.dataset.sound;
      resolve();
    };
    if (files.has(path(clip))) {
      player.src = source(`${path(clip)}${natural ? "-asli" : ""}`);
      player.onended = player.onerror = done;
      stop = () => {
        player.pause();
        done();
      };
      player.play().catch(done);
      return;
    }
    const voice = findVoice(clip.course.pack, clip.variety ?? "");
    if (!voice) return done();
    const u = new SpeechSynthesisUtterance(clip.text);
    u.voice = voice;
    u.lang = voice.lang;
    u.rate = natural ? 1 : 1 / clip.course.pace.stretch;
    u.onend = u.onerror = done;
    stop = () => {
      speechSynthesis.cancel();
      done();
    };
    speechSynthesis.speak(u);
  });
}

export function silence(): void {
  stop();
}

/** Plays by itself only when the learner wants that. */
export function autoplay(clip: Clip): Promise<void> {
  return sound.auto ? play(clip) : Promise.resolve();
}

export function soundButton(clip: Clip, label = "Dengar", kind = "sound", natural?: boolean): HTMLButtonElement | null {
  if (!canPlay(clip)) return null;
  const b = h("button", { type: "button", class: kind }, icon(natural ? "fast" : "sound"), h("span", {}, label));
  b.addEventListener("click", async () => {
    b.classList.add("on");
    await play(clip, natural);
    b.classList.remove("on");
  });
  return b;
}

/** Slow and natural side by side. A recording is needed: a device voice has no natural version. */
export function soundPair(clip: Clip): HTMLElement {
  const both = files.has(path(clip));
  return h("div", { class: "sounds" },
    soundButton(clip, both ? "Dengar pelan" : "Dengar", "sound big", both ? false : undefined),
    both ? soundButton(clip, "Tempo asli", "sound", true) : null);
}
