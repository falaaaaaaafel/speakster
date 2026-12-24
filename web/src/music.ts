import { source } from "./sound.js";

/** Soft music and city sounds. Lessons are always silent. */
export const music = { city: true };

const LOUD = 0.32;
const player = new Audio();
player.loop = true;
player.preload = "none";
let wanted: string | null = null;
let fading = 0;

function fade(to: number, then = () => {}): void {
  clearInterval(fading);
  fading = window.setInterval(() => {
    const step = to > player.volume ? 0.02 : -0.04;
    const next = player.volume + step;
    const there = step > 0 ? next >= to : next <= to;
    player.volume = Math.min(1, Math.max(0, there ? to : next));
    if (there) {
      clearInterval(fading);
      then();
    }
  }, 50);
}

function begin(): void {
  if (!wanted || !music.city || document.hidden) return;
  const src = source(`music/${wanted}`);
  if (!player.src.endsWith(src)) {
    player.src = src;
    player.volume = 0;
  }
  // Browsers wait for the first tap. The listener below tries again.
  player.play().then(() => fade(LOUD), () => {});
}

/** Names the city whose music may play now, or `null` for silence. */
export function ambience(language: string | null): void {
  wanted = language;
  if (language) begin();
  else if (!player.paused) fade(0, () => player.pause());
}

addEventListener("pointerup", () => player.paused && begin());
document.addEventListener("visibilitychange", () => (document.hidden ? player.pause() : begin()));
