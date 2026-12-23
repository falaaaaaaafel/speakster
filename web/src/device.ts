import { check_answer } from "./pkg/core.js";
import { timing } from "./lesson.js";
import type { Course } from "./types.js";
import { byId, foreign, h } from "./ui.js";
import { findVoice, onVoices, speak } from "./voice.js";

interface Probe { id: string; label: string; course: Course; variety: string; text: string }

export function renderDevice(courses: Course[], loadMs: number): void {
  const probes: Probe[] = courses.flatMap((course) =>
    course.pack.voices.map(([variety]) => {
      const item = course.unit.items.find((i) => (variety ? i.variety === variety : true) && i.text.length > 9);
      return {
        id: `${course.pack.tag}-${variety || "utama"}`,
        label: variety ? `${course.pack.name}, ${variety}` : course.pack.name,
        course, variety, text: item?.text ?? "",
      };
    }),
  );
  const voices = byId("voices");
  onVoices(() => {
    const chosen = new Map([...voices.querySelectorAll<HTMLInputElement>("input:checked")].map((i) => [i.name, i.value]));
    voices.replaceChildren(...probes.map((p) => {
      const voice = findVoice(p.course.pack, p.variety);
      const row = h("li", {}, h("strong", {}, p.label));
      if (!voice) {
        row.append(h("span", {}, "Tidak ada suara di perangkat ini"));
        return row;
      }
      row.append(
        h("button", { type: "button", click: () => speak(voice, p.text, p.course.pace) }, "Putar"),
        foreign(p.course.pack, p.text),
        h("fieldset", { class: "verdict" }, h("legend", { class: "hidden" }, `Hasil ${p.label}`),
          ...["Jelas", "Aneh", "Tidak bunyi"].map((v) => radio(`v-${p.id}`, v, chosen.get(`v-${p.id}`) === v))),
      );
      return row;
    }));
  });

  const typed: [string, string][] = [["kb-ar", "مرحبا"], ["kb-zh", "你好"]];
  for (const [id, want] of typed) {
    byId(id).addEventListener("input", (e) => {
      const ok = check_answer((e.target as HTMLInputElement).value, [want]) === "exact";
      byId(`${id}-result`).textContent = ok ? "Cocok, papan ketik berfungsi." : "";
    });
  }

  byId("copy").addEventListener("click", async () => {
    const picked = (name: string) =>
      document.querySelector<HTMLInputElement>(`input[name="${CSS.escape(name)}"]:checked`)?.value ?? "belum dijawab";
    const report = [
      "Hasil uji Speakster Fase 0",
      `Peramban: ${navigator.userAgent}`,
      `Layar: ${innerWidth}x${innerHeight}, rasio ${devicePixelRatio}`,
      `Inti Rust siap: ${loadMs.toFixed(0)} ms`,
      `Jawaban terlama: ${timing.count ? `${timing.worst.toFixed(1)} ms dari ${timing.count} jawaban` : "belum ada jawaban"}`,
      `Harakat jelas: ${picked("q-harakat")}`,
      `Arah Arab benar: ${picked("q-rtl")}`,
      ...typed.map(([id]) => `Ketik ${id}: ${byId(`${id}-result`).textContent ? "berfungsi" : "belum cocok"}`),
      ...probes.map((p) => {
        const voice = findVoice(p.course.pack, p.variety);
        return `Suara ${p.label}: ${voice ? `${voice.name} (${voice.lang}), ${picked(`v-${p.id}`)}` : "tidak ada"}`;
      }),
    ].join("\n");
    const out = byId("report") as HTMLTextAreaElement;
    out.value = report;
    out.hidden = false;
    try {
      await navigator.clipboard.writeText(report);
      byId("copied").textContent = "Tersalin. Tempel di percakapan kita.";
    } catch {
      out.select();
      byId("copied").textContent = "Tidak bisa menyalin otomatis. Tekan lama teks di bawah, lalu salin.";
    }
  });
}

export function radio(name: string, value: string, checked = false): HTMLElement {
  const id = `${name}-${value.replace(/\s/g, "")}`;
  return h("label", { for: id }, h("input", { type: "radio", name, value, id, checked }), h("span", {}, value));
}
