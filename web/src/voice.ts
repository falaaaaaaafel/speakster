import type { Course, Pack } from "./types.js";

const available = () => ("speechSynthesis" in window ? speechSynthesis.getVoices() : []);
const norm = (tag: string) => tag.replace("_", "-").toLowerCase();

/** A dialect only matches its own voices, so Levantine is never read by a Fusha voice. */
export function findVoice(pack: Pack, variety: string): SpeechSynthesisVoice | undefined {
  const own = pack.voices.find(([name]) => name === variety) ?? pack.voices.find(([name]) => name === "");
  for (const tag of own?.[1] ?? []) {
    const voice = available().find((v) => norm(v.lang) === norm(tag));
    if (voice) return voice;
  }
  return undefined;
}

/** Device voices have no expression, so only the speed follows the level. */
export function speak(voice: SpeechSynthesisVoice, text: string, pace: Course["pace"]): void {
  speechSynthesis.cancel();
  const u = new SpeechSynthesisUtterance(text);
  u.voice = voice;
  u.lang = voice.lang;
  u.rate = 1 / pace.stretch;
  speechSynthesis.speak(u);
}

/** Android fills the voice list late. */
export function onVoices(update: () => void): void {
  update();
  if (!("speechSynthesis" in window)) return;
  speechSynthesis.addEventListener("voiceschanged", update);
  setTimeout(update, 1500);
}
