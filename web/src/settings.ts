import { sound } from "./sound.js";
import { kept } from "./store.js";
import type { Pack } from "./types.js";
import { button, display, h } from "./ui.js";

interface Actions {
  pack: Pack;
  changed(): void;
  backup(): string;
  /** Returns how many answers were new. Throws when the text is not a backup. */
  restore(text: string): number;
  erase(): void;
}

export function settingsView(a: Actions): HTMLElement {
  const toggle = <T extends object>(group: T, key: keyof T & string, label: string, help: string) => {
    const box = h("input", { type: "checkbox", id: `set-${key}`, checked: Boolean(group[key]), change: () => {
      Object.assign(group, { [key]: box.checked });
      a.changed();
    } });
    return h("label", { class: "toggle" }, box, h("span", {}, label, h("small", {}, help)));
  };

  const said = h("p", { class: "said", role: "status" });
  const text = h("textarea", { id: "backup", rows: "4", "aria-label": "Teks cadangan", spellcheck: "false", placeholder: "Tempel teks cadangan di sini" });
  const copy = async () => {
    text.value = a.backup();
    try {
      await navigator.clipboard.writeText(text.value);
      said.textContent = "Tersalin. Tempel di catatan atau pesan untuk dirimu sendiri.";
    } catch {
      text.select();
      said.textContent = "Salin teks di kotak itu, lalu simpan di tempat aman.";
    }
  };
  const restore = () => {
    try {
      if (!text.value.trim()) throw new Error("empty");
      const added = a.restore(text.value.trim());
      said.textContent = added ? `${added} jawaban ditambahkan ke kemajuanmu.` : "Semua isi cadangan itu sudah ada di sini.";
    } catch {
      said.textContent = "Teks itu bukan cadangan Speakster yang utuh. Kemajuanmu tidak berubah.";
    }
  };

  const erase = h("div", { class: "actions" });
  const erased = h("p", { class: "said", role: "status" });
  const ask = () => erase.replaceChildren(button("Hapus semua kemajuan", () => {
    const back = button("Batal", ask);
    erase.replaceChildren(button("Ya, hapus", () => {
      a.erase();
      ask();
      erased.textContent = "Kemajuan di browser ini sudah dihapus.";
    }, "danger"), back);
    erased.textContent = "Kemajuan kelima bahasa akan hilang dari browser ini. Lanjutkan?";
    back.focus();
  }));
  ask();

  return h("div", { class: "wrap page" },
    h("h1", { tabindex: "-1" }, "Pengaturan"),
    h("section", {}, h("h2", {}, "Tulisan dan suara"),
      a.pack.rtl ? toggle(display, "harakat", "Tampilkan harakat", "Tanda kecil penunjuk bunyi vokal.") : null,
      a.pack.needs_reading ? toggle(display, "reading", "Tampilkan cara baca", "Huruf Latin di bawah kalimat.") : null,
      toggle(sound, "auto", "Putar suara otomatis", "Matikan saat kamu di tempat umum."),
      toggle(sound, "natural", "Pakai tempo asli", "Tanpa ini, suara diputar sedikit lebih pelan dengan jeda lebih panjang.")),
    h("section", {}, h("h2", {}, "Cadangan"),
      h("p", {}, kept
        ? "Kemajuanmu hanya tersimpan di browser ini. Menghapus data browser ikut menghapusnya, jadi simpan cadangan sesekali."
        : "Browser ini menolak penyimpanan, jadi kemajuanmu hilang saat halaman ditutup. Salin cadangan sebelum menutupnya."),
      h("div", { class: "actions" }, button("Salin cadangan", () => void copy()), button("Masukkan cadangan", restore)),
      text, said),
    h("section", {}, h("h2", {}, "Mulai dari awal"), erase, erased),
    h("section", {}, h("h2", {}, "Tentang"),
      h("p", {}, "Pelajaran, tokoh, dan suaranya dibuat AI dan diperiksa AI. Belum ada penutur asli yang memeriksanya, jadi masih mungkin ada yang keliru."),
      h("p", {}, "Ini versi uji: isinya masih draf dan baru ada satu unit untuk setiap bahasa. Jawabanmu tidak dikirim ke mana pun.")));
}
