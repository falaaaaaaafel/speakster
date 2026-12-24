/** Where each language is at home. The five cities follow one day, from dawn to the blue hour. */
export type SpotId = "a" | "b" | "c" | "d" | "exam" | "shop";
/** The four places of a unit, in the order in which the journey reaches them. */
export const MISSIONS = ["a", "b", "c", "d"] as const satisfies SpotId[];

export interface Spot {
  /** Short name for the map. */
  name: string;
  /** "di kafe", for sentences. */
  at: string;
  /** What a visitor finds there. */
  text: string;
}
/** Colours of the light. `sky` runs from the top to the horizon. */
export interface Light {
  sky: [string, string, string];
  sun: string;
  strength: number;
  shade: string;
  ambient: number;
}
export interface World {
  city: string;
  /** Completes "Lyon ...". */
  hour: string;
  /** What the picture of the city shows. */
  scene: string;
  persona: string;
  learner: string;
  spots: Record<SpotId, Spot>;
  /** Objects of the unit that lie in each place, with their position in percent of the picture. */
  things: Record<(typeof MISSIONS)[number], [id: string, x: number, y: number][]>;
  exams: string;
  light: Light;
  /** From where to where the water runs, seen from above. */
  water: [far: number, near: number] | null;
  bridge: boolean;
  ground: "grass" | "stone" | "sand";
  /** Places that stand somewhere else than usual. */
  moved?: Partial<Record<SpotId | "sight-1" | "sight-2", [x: number, z: number]>>;
  /** Heights of the two famous buildings. */
  sights: [number, number];
  ride: { z: number; height: number; floats: boolean };
  air: "petals" | "leaves" | "pollen" | "birds" | "lanterns";
  /** Shape and tilt of the passport stamp. */
  stamp: { path: string; tilt: number };
  petal: string;
}

const LEAF = "M10 0C16 4 19 11 10 24 1 11 4 4 10 0z";
const PETAL = "M10 0c7 3 10 10 7 16-2 5-12 5-14 0C0 10 3 3 10 0z";
const exam = { name: "Gedung ujian", at: "di gedung ujian", text: "Simulasi ujian untuk melihat seberapa siap kamu." };
const shop = (text: string): Spot => ({ name: "Toko suvenir", at: "di toko suvenir", text });

export const WORLDS: Record<string, World> = {
  french: {
    city: "Lyon", hour: "saat fajar", persona: "Camille", learner: "Budi", petal: PETAL,
    scene: "Lyon saat fajar dengan sungai Saône, atap merah, dan basilika putih di atas bukit",
    spots: {
      a: { name: "Kafe", at: "di kafe", text: "Kafe baru buka. Mesin kopinya sudah panas, dan Camille menunggumu di dalam." },
      b: { name: "Toko roti", at: "di toko roti", text: "Roti pagi baru keluar dari oven. Di sini ada satu kebiasaan penting sebelum memesan." },
      c: { name: "Lapak buku", at: "di lapak buku", text: "Penjual buku bekas membuka peti hijaunya di tepi sungai Saône." },
      d: { name: "Sekolah", at: "di sekolah", text: "Hari pertama kursus. Camille berdiri di lorong dan ingin berkenalan." },
      exam, shop: shop("Syal sutra, kue praline merah muda, dan boneka kecil."),
    },
    things: { a: [["cafe", 47, 77], ["cle", 26, 60]], b: [["pain", 50, 74], ["cle", 78, 70]], c: [["livre", 32, 62], ["pain", 72, 78]], d: [["livre", 50, 72], ["cafe", 72, 68]] },
    exams: "DELF A1",
    light: { sky: ["#8fb4d9", "#f3c9b8", "#ffe6c0"], sun: "#ffdcb0", strength: 2.1, shade: "#c9b8d8", ambient: 1.9 },
    water: [-3.5, -2.2], bridge: true, ground: "grass", moved: { c: [2.5, -0.9], exam: [2.5, 1.75] }, sights: [3.1, 3.2],
    ride: { z: -2.75, height: 0.95, floats: true }, air: "petals",
    stamp: { path: "M60 4a56 36 0 1 0 .1 0z", tilt: -8 },
  },
  english: {
    city: "New York", hour: "di pagi musim gugur", persona: "Maya", learner: "Arif",
    petal: "M10 24V12C4 13 0 8 1 2c4 0 7 1 9 4 2-3 5-4 9-4 1 6-3 11-9 10z",
    scene: "New York di pagi musim gugur dengan East River, gedung tinggi, dan pohon kuning",
    spots: {
      a: { name: "Diner", at: "di diner", text: "Kursi merah, kopi yang diisi ulang, dan Maya di meja dekat jendela." },
      b: { name: "Rumah bata", at: "di rumah bata", text: "Rumah tua Brooklyn dengan tangga depan yang tinggi. Tangga itu punya cerita." },
      c: { name: "Stasiun", at: "di stasiun kereta bawah tanah", text: "Peron kereta bawah tanah. Orang saling menyapa sambil menunggu." },
      d: { name: "Sekolah", at: "di sekolah", text: "Hari pertama kelas. Maya menyapamu lebih dulu." },
      exam, shop: shop("Bola salju, topi, dan menara kecil."),
    },
    things: { a: [["coffee", 60, 66], ["bread", 34, 70]], b: [["key", 50, 68], ["book", 74, 72]], c: [["book", 50, 74], ["coffee", 74, 72]], d: [["key", 34, 74], ["bread", 62, 72]] },
    exams: "IELTS, yang biasanya diambil mulai tingkat B1",
    light: { sky: ["#6fa3d2", "#bcd6e6", "#ffe9bf"], sun: "#ffe2a6", strength: 2.4, shade: "#b9c4d8", ambient: 1.8 },
    water: [-6.4, -3.7], bridge: false, ground: "stone", moved: { "sight-1": [-1.7, -4.9], "sight-2": [3.1, -4.6] }, sights: [3.3, 3.3],
    ride: { z: 0.55, height: 0.85, floats: false }, air: "leaves",
    stamp: { path: "M10 8h100a6 6 0 0 1 6 6v52a6 6 0 0 1-6 6H10a6 6 0 0 1-6-6V14a6 6 0 0 1 6-6z", tilt: 5 },
  },
  german: {
    city: "Berlin", hour: "di siang yang cerah", persona: "Jonas", learner: "Dewi", petal: LEAF,
    scene: "Berlin di siang hari dengan sungai Spree, katedral berkubah hijau, dan pohon linden",
    spots: {
      a: { name: "Toko roti", at: "di toko roti", text: "Roti gandum hitam, pretzel, dan kopi. Jonas sudah memilih meja." },
      b: { name: "Stasiun", at: "di stasiun", text: "Kereta datang dari segala penjuru, dan setiap daerah membawa sapaannya sendiri." },
      c: { name: "Pasar", at: "di pasar", text: "Pasar mingguan. Pedagang menyapa setiap orang yang lewat." },
      d: { name: "Sekolah", at: "di sekolah", text: "Volkshochschule, tempat orang dewasa belajar apa saja. Jonas menunggumu di sana." },
      exam, shop: shop("Beruang kecil dan cangkir keramik biru."),
    },
    things: { a: [["kaffee", 58, 72], ["brot", 28, 62]], b: [["schluessel", 50, 76], ["buch", 74, 74]], c: [["brot", 50, 76], ["kaffee", 76, 70]], d: [["buch", 50, 72], ["schluessel", 74, 72]] },
    exams: "Goethe-Zertifikat A1",
    light: { sky: ["#5f9fdb", "#b9dcf0", "#eef6e6"], sun: "#fff3d2", strength: 2.5, shade: "#b4c8dc", ambient: 1.9 },
    water: [-3.5, -2.2], bridge: true, ground: "grass", sights: [2.7, 4.2],
    ride: { z: 3.05, height: 0.95, floats: false }, air: "pollen",
    stamp: { path: "M32 4h56l28 36-28 36H32L4 40z", tilt: -5 },
  },
  arabic: {
    city: "Beirut", hour: "saat matahari terbenam", persona: "Layān", learner: "Budi", petal: PETAL,
    scene: "Beirut saat matahari terbenam dengan laut tenang, rumah batu, dan gunung ungu",
    spots: {
      a: { name: "Pasar tua", at: "di pasar tua", text: "Lengkungan batu, rempah, dan teko kuningan. Layān mengenal semua penjualnya." },
      b: { name: "Rumah tamu", at: "di rumah tamu", text: "Tuan rumah sudah menyeduh kopi. Cara menolaknya pun ada aturannya." },
      c: { name: "Corniche", at: "di Corniche", text: "Jalan tepi laut. Menjelang malam semua orang berjalan-jalan di sini." },
      d: { name: "Sekolah", at: "di sekolah", text: "Sekolah tua berdinding batu. Layān ingin tahu dari mana kamu datang." },
      exam, shop: shop("Cangkir kopi kecil dan kotak kayu bertatah."),
    },
    things: { a: [["khubz", 54, 74], ["miftah", 78, 70]], b: [["qahwa", 50, 74], ["kitab", 74, 72]], c: [["kitab", 50, 76], ["khubz", 74, 74]], d: [["miftah", 48, 74], ["qahwa", 72, 72]] },
    exams: "TOAFL",
    light: { sky: ["#6d79b8", "#f2a27c", "#ffd79a"], sun: "#ffb877", strength: 2.4, shade: "#a99bcb", ambient: 1.8 },
    water: [5.7, 7.6], bridge: false, ground: "sand", moved: { "sight-1": [-2.2, 6.7], "sight-2": [2.4, -4.3] }, sights: [1.7, 3.6],
    ride: { z: 6.1, height: 0.95, floats: true }, air: "birds",
    stamp: { path: "M6 76V40C6 18 30 4 60 4s54 14 54 36v36z", tilt: 7 },
  },
  mandarin: {
    city: "Beijing", hour: "di ujung senja", persona: "Lín Yuè", learner: "Budi", petal: LEAF,
    scene: "Beijing di ujung senja dengan danau, pohon dedalu, dan atap melengkung",
    spots: {
      a: { name: "Kedai teh", at: "di kedai teh", text: "Lampion mulai menyala. Lín Yuè menuang teh pertama." },
      b: { name: "Siheyuan", at: "di siheyuan", text: "Rumah dengan halaman di tengah. Satu keluarga bisa tinggal di sini turun-temurun." },
      c: { name: "Jembatan", at: "di jembatan", text: "Jembatan batu di danau Houhai, tempat orang berhenti sebentar untuk mengobrol." },
      d: { name: "Sekolah", at: "di sekolah", text: "Kelas malam baru mulai. Lín Yuè duduk di sebelahmu." },
      exam, shop: shop("Kipas sutra dan lampion kertas."),
    },
    things: { a: [["cha", 50, 74], ["shu", 76, 72]], b: [["pingguo", 50, 72], ["yaoshi", 74, 72]], c: [["pingguo", 48, 78], ["cha", 74, 78]], d: [["shu", 50, 72], ["yaoshi", 74, 72]] },
    exams: "HSK 1",
    light: { sky: ["#25376e", "#6d6fae", "#f0b48a"], sun: "#c9c4ff", strength: 1.7, shade: "#7f86c4", ambient: 1.9 },
    water: [-3.6, -2.1], bridge: true, ground: "stone", moved: { c: [2.5, -0.9], exam: [2.5, 1.75] }, sights: [3.1, 3.2],
    ride: { z: 3.05, height: 1, floats: false }, air: "lanterns",
    stamp: { path: "M8 4h104v72H8z", tilt: -4 },
  },
};

export const NIGHT: Light = { sky: ["#0d1536", "#22306a", "#4a4a80"], sun: "#93a5ff", strength: 1.1, shade: "#5866b0", ambient: 1.5 };

export const ORDER = Object.keys(WORLDS);
export const worldOf = (language: string): World => WORLDS[language]!;
