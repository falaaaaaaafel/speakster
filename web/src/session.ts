import { Exercise, type Learner } from "./pkg/core.js";
import { autoplay, silence, soundButton, soundPair, type Clip } from "./sound.js";
import type { Course, Item, Known, Line, Screen, Task, Turn } from "./types.js";
import { image } from "./art.js";
import { celebrate, finishedOn, type MissionId, stamp, stopsOf } from "./journey.js";
import { frame } from "./place.js";
import { faceOf, prepare, Stage } from "./stage.js";
import { coins } from "./traveller.js";
import { button, foreign, h, icon, inDays, labelled, mixed, reading, variety } from "./ui.js";
import { worldOf } from "./worlds.js";

export interface App {
  learner: Learner;
  view: HTMLElement;
  course(unit: string): Course;
  now(): number;
  save(): void;
  /** Back to the start screen. */
  home(): void;
}

/** Where a screen takes place. Sentences of the second part are learned in the third place. */
function placeOf(course: Course, screen: Screen, first: number): MissionId {
  if (screen.screen === "story") return "b";
  if (screen.screen === "dialog") return "d";
  const item = "item" in screen ? screen.item : course.unit.note.item;
  return course.unit.items.findIndex((i) => i.id === item) < first ? "a" : "c";
}

function storyStage(stage: Stage, { unit }: Course): void {
  const { photo } = unit.story;
  if (photo) return stage.show(photo.file, photo.alt);
  stage.at("b").persona("friendly");
}

/** Runs the session the core has started, one screen at a time. */
export function runSession(app: App, language: string): void {
  const world = worldOf(language);
  const practised = new Set<string>();
  const finished = () => {
    const stops = stopsOf(app.learner, language);
    return new Map(stops.map((s) => [s.unit, finishedOn(stops, s.unit)]));
  };
  const before = finished();
  const purse = app.learner.coins();
  const stage = new Stage(language);
  prepare(language, "friendly", "happy", "listening", "cheer");
  const bar = h("div", { class: "bar", role: "progressbar", "aria-label": "Kemajuan sesi", "aria-valuemin": "0" }, h("i"));
  const sheet = h("div", { class: "sheet" });
  const root = frame(stage, [h("button", { type: "button", class: "quiet", "aria-label": "Berhenti dulu", click: leave }, icon("close")), bar], sheet, "meet");
  app.view.replaceChildren(root);

  function put(kind: string, body: HTMLElement): void {
    root.dataset.screen = kind;
    sheet.replaceChildren(body);
    body.querySelector<HTMLElement>("h1")?.focus({ preventScroll: true });
    scrollTo(0, 0);
  }

  function show(): void {
    silence();
    const text = app.learner.screen();
    if (!text) return summary();
    const screen: Screen = JSON.parse(text);
    if ("item" in screen) practised.add(`${screen.unit}/${screen.item}`);
    bar.setAttribute("aria-valuemax", String(screen.total));
    bar.setAttribute("aria-valuenow", String(screen.done));
    bar.style.setProperty("--done", String(screen.done / screen.total));
    const body = h("div", { class: "screen" });
    const course = app.course(screen.unit);
    const first = stopsOf(app.learner, language).find((s) => s.unit === screen.unit)?.total ?? 0;
    stage.at(placeOf(course, screen, first));
    let left = false;
    const finish = (correct = true, helped = false) => {
      if (left) return;
      left = true;
      app.learner.finish(crypto.randomUUID(), app.now(), correct, helped);
      app.save();
      show();
    };
    const at: Scene = { course, body, stage, finish };
    switch (screen.screen) {
      case "meet": meet(at, itemOf(at.course, screen.item)); break;
      case "note": note(at); break;
      case "listen": listen(at, screen.item, screen.choices); break;
      case "recall": recall(at, screen.item, screen.choices); break;
      case "exercise": exercise(at, at.course.unit.exercises.find((e) => e.id === screen.exercise)!); break;
      case "story": story(at); break;
      case "dialog": dialog(at); break;
    }
    put(screen.screen, body);
  }

  function leave(): void {
    silence();
    app.home();
  }

  function summary(): void {
    const known: Known[] = JSON.parse(app.learner.progress(language, app.now()));
    const rows = known.filter((k) => practised.has(`${k.unit}/${k.item}`)).sort((a, b) => a.due_in - b.due_in);
    const after = finished();
    const day = [...after].find(([unit, d]) => d !== null && before.get(unit) === null)?.[1] ?? null;
    bar.style.setProperty("--done", "1");
    const earned = app.learner.coins() - purse;
    stage.persona(day === null ? "happy" : "feast");
    const petals = celebrate(world);
    if (petals) root.append(petals);
    put("summary", h("div", { class: "screen" },
      day === null ? null : h("div", { class: "earned" }, stamp(world, day)),
      title("Sesi selesai"),
      day === null ? null : h("p", {}, h("strong", {}, `Stempel ${world.city} masuk ke paspormu.`)),
      earned > 0 ? h("p", { class: "gain" }, coins(earned), h("span", {}, "dari jawaban tanpa bantuan")) : null,
      h("p", {}, "Yang kamu jawab tanpa bantuan diulang lebih lama lagi. Kamu tidak perlu mengingat jadwalnya."),
      h("ul", { class: "rows" }, ...rows.map((k) => {
        const course = app.course(k.unit);
        return h("li", {}, h("span", {}, foreign(course.pack, itemOf(course, k.item).text)), h("span", { class: "when" }, inDays(k.due_in)));
      })),
      h("div", { class: "actions" }, button("Kembali ke kota", leave, "primary"))));
  }

  show();
}

/** A story from its place, to read again. Nothing is asked or logged. */
export function readStory(app: App, course: Course): void {
  const stage = new Stage(course.unit.language);
  storyStage(stage, course);
  app.view.replaceChildren(frame(stage, [h("button", { type: "button", class: "quiet", "aria-label": "Kembali", click: app.home }, icon("back"))],
    h("div", { class: "sheet" }, h("div", { class: "screen" }, ...told(course), h("div", { class: "actions" }, button("Kembali ke kota", app.home, "primary")))), "story"));
  app.view.querySelector<HTMLElement>("h1")?.focus({ preventScroll: true });
  scrollTo(0, 0);
}

/** What every screen gets. */
interface Scene {
  course: Course;
  body: HTMLElement;
  stage: Stage;
  finish: Finish;
}
type Finish = (correct?: boolean, helped?: boolean) => void;

export const itemOf = (course: Course, id: string): Item => course.unit.items.find((i) => i.id === id)!;
export const clipOf = (course: Course, item: Item): Clip => ({ course, line: item.id, text: item.text, variety: item.variety });

const title = (text: string | Node, kind = "") => h("h1", { tabindex: "-1", class: kind }, text);

function meet({ course, body, stage, finish }: Scene, item: Item): void {
  const clip = clipOf(course, item);
  if (item.speaker === "companion") stage.traveller();
  else stage.persona(faceOf(item.mood));
  body.append(
    h("p", { class: "kicker" }, "Baru ", variety(item.variety)),
    title(foreign(course.pack, item.text), "word"),
    reading(item) ?? "",
    h("p", { class: "meaning" }, item.meaning),
    soundPair(clip),
    h("div", { class: "actions" }, button("Lanjut", () => finish(), "primary")));
  void autoplay(clip);
}

function note({ course, body, stage, finish }: Scene): void {
  const { note } = course.unit;
  stage.persona("friendly");
  body.append(
    h("p", { class: "kicker" }, labelled("info", "Catatan")),
    title(note.title),
    h("p", { class: "note" }, mixed(note.body)),
    h("div", { class: "actions" }, button("Lanjut", () => finish(), "primary")));
}

/** Title, text, the origin of the picture and the sources of a story. */
function told({ unit }: Course): HTMLElement[] {
  const { story } = unit;
  const { photo } = story;
  const link = (text: string, url: string) => h("a", { href: url, target: "_blank", rel: "noopener" }, text);
  return [
    title(story.title, "tale"),
    ...story.text.map((p) => h("p", { class: "note" }, mixed(p))),
    h("details", { class: "origin" }, h("summary", {}, photo ? `Foto: ${photo.author}. Sumber kisah` : "Lukisan dibuat AI. Sumber kisah"),
      photo ? h("p", {}, `${photo.alt}. Foto oleh ${photo.author}, `, link(photo.license, photo.license_url), ", ", link("halaman asli", photo.source), ".") : null,
      h("ul", {}, ...story.sources.map((s) => h("li", {}, link(s.name, s.url))))),
  ];
}

function story(at: Scene): void {
  const { question: q } = at.course.unit.story;
  storyStage(at.stage, at.course);
  question({
    ...at, item: null, stage: null,
    head: [...told(at.course), h("h2", {}, mixed(q.prompt))],
    input: choice(q.options.map((o) => ({ value: o, label: mixed(o) }))),
    exercise: new Exercise([q.answer]),
    check: (e, value) => e.choose(value),
    hintLabel: "Beri petunjuk",
    hint: () => mixed(q.hint),
    answer: mixed(q.answer),
    why: mixed(q.why),
  });
}

function listen(at: Scene, id: string, choices: string[]): void {
  const { course } = at;
  const item = itemOf(course, id);
  const written = h("p", { class: "context", hidden: true }, foreign(course.pack, item.text), reading(item));
  question({
    ...at, item,
    head: [h("p", { class: "kicker" }, labelled("sound", "Dengarkan")), title("Siapa yang mengatakannya?"), h("p", {}, "Cari orang yang pikirannya cocok dengan suara itu."), soundPair(clipOf(course, item)), written],
    input: choice(choices.map((c, i) => ({ value: c, label: citizen(course, i, itemOf(course, c).meaning) })), false, "crowd"),
    exercise: new Exercise([id]),
    check: (e, value) => e.choose(value),
    hintLabel: "Tampilkan tulisannya",
    hint: () => {
      written.hidden = false;
      return "Ini tulisannya. Dengar sekali lagi, lalu pilih.";
    },
    answer: item.meaning,
    why: null,
  });
  void autoplay(clipOf(course, item));
}

function recall(at: Scene, id: string, choices: string[]): void {
  const { course } = at;
  const item = itemOf(course, id);
  const input = choice(choices.map((c) => {
    const other = itemOf(course, c);
    return { value: c, label: h("span", {}, foreign(course.pack, other.text), reading(other)) };
  }), course.pack.rtl, "spoken");
  question({
    ...at, item,
    head: [h("p", { class: "kicker" }, labelled("talk", "Bagaimana mengatakannya?")), title(item.meaning)],
    input,
    exercise: new Exercise([id]),
    check: (e, value) => e.choose(value),
    hintLabel: "Beri petunjuk",
    hint: () => {
      const tried = input.value();
      input.drop(tried && tried !== id ? tried : choices.find((c) => c !== id)!);
      return "Satu pilihan yang salah sudah dicoret.";
    },
    answer: foreign(course.pack, item.text),
    why: null,
  });
}

function exercise(at: Scene, task: Task): void {
  const { course } = at;
  const { pack } = course;
  const text = task.answers[0] ?? "";
  question({
    ...at, item: itemOf(course, task.item),
    head: [
      title(mixed(task.prompt)),
      ...(task.context ? [h("p", { class: "context", lang: pack.tag, dir: pack.rtl ? "rtl" : "ltr" }, foreign(pack, task.context))] : []),
    ],
    input: task.kind === "type" ? typed(course, course.keys[task.id] ?? []) : task.kind === "order" ? tiles(course, task.options) : choice(
      task.options.map((o) => ({ value: o, label: task.options_indonesian ? o : foreign(pack, o) })), pack.rtl && !task.options_indonesian),
    exercise: new Exercise(task.answers),
    check: (e, value) => e.answer(value),
    hintLabel: "Beri petunjuk",
    hint: () => mixed(task.hint),
    answer: task.options_indonesian ? text : foreign(pack, text),
    why: mixed(task.why),
  });
}

interface Input {
  el: HTMLElement;
  value(): string;
  lock(): void;
}

interface Question {
  course: Course;
  /** Sentence to hear afterwards. */
  item: Item | null;
  body: HTMLElement;
  /** Reacts to the answer. */
  stage: Stage | null;
  finish: Finish;
  head: HTMLElement[];
  input: Input;
  exercise: Exercise;
  check(e: Exercise, value: string): string;
  hintLabel: string;
  hint(): string | Node;
  answer: string | Node;
  why: Node | null;
}

/** Asks, helps once, then shows the answer. The core decides which step comes next. */
function question(q: Question): void {
  const feedback = h("div", { class: "feedback", role: "status" });
  q.stage?.persona("listening");
  const help = button(labelled("hint", q.hintLabel), () => step(q.exercise.help(), true));
  const actions = h("div", { class: "actions" }, h("button", { class: "primary", type: "submit" }, "Periksa"), help);
  let answered = false;

  function step(result: string, asked: boolean): void {
    if (result === "hint") {
      help.hidden = true;
      q.stage?.persona("cheer");
      feedback.className = "feedback hint";
      feedback.replaceChildren(icon("hint"), h("p", {}, h("strong", {}, asked ? "" : "Belum tepat. "), q.hint()));
      return;
    }
    answered = true;
    const { correct, helped, marks_missing } = q.exercise;
    q.stage?.persona(correct ? "happy" : "cheer");
    feedback.className = `feedback ${correct ? "right" : "shown"}`;
    const lead = !correct ? "Jawabannya: " : marks_missing ? "Benar. Perhatikan tandanya: " : "Benar.";
    feedback.replaceChildren(icon(correct ? "done" : "story"), h("div", {},
      h("p", {}, h("strong", {}, lead), !correct || marks_missing ? q.answer : null),
      q.why ? h("p", {}, q.why) : null,
      q.item ? soundButton(clipOf(q.course, q.item), "Dengar kalimatnya") : null));
    q.input.lock();
    q.exercise.free();
    const next = button("Lanjut", () => q.finish(correct, helped), "primary");
    actions.replaceChildren(next);
    next.focus({ preventScroll: true });
    feedback.scrollIntoView({ block: "nearest" });
  }

  q.body.append(
    ...q.head,
    h("form", {
      submit: (e) => {
        e.preventDefault();
        if (answered) return;
        const value = q.input.value();
        if (value) return step(q.check(q.exercise, value), false);
        feedback.className = "feedback hint";
        feedback.replaceChildren(icon("hint"), h("p", {}, "Isi jawabanmu dulu."));
      },
    }, q.input.el, feedback, actions));
}

/** Someone from the city, with a thought. */
const citizen = ({ unit }: Course, n: number, thought: string) =>
  h("span", { class: "citizen" }, h("span", { class: "face" }, image(`${unit.language}-person-${(n % 3) + 1}`)), h("span", { class: "thought" }, thought));

function choice(options: { value: string; label: string | Node }[], rtl = false, kind = ""): Input & { drop(value: string): void } {
  const set = h("fieldset", { class: `choices ${kind}`, dir: rtl ? "rtl" : "ltr" }, h("legend", { class: "hidden" }, "Pilihan"));
  options.forEach(({ value, label }, i) =>
    set.append(h("label", {}, h("input", { type: "radio", name: "choice", value, id: `choice-${i}` }), h("span", {}, label))));
  const inputs = () => [...set.querySelectorAll("input")];
  return {
    el: set,
    value: () => inputs().find((i) => i.checked)?.value ?? "",
    lock: () => (set.disabled = true),
    drop: (value) => {
      const input = inputs().find((i) => i.value === value);
      if (!input) return;
      input.checked = false;
      input.disabled = true;
      input.closest("label")!.classList.add("dropped");
    },
  };
}

function typed(course: Course, keys: string[]): Input {
  const field = h("input", {
    id: "answer", type: "text", dir: "auto", lang: course.pack.tag, "aria-label": "Jawabanmu",
    autocomplete: "off", autocapitalize: "off", autocorrect: "off", spellcheck: "false", enterkeyhint: "done",
  });
  // The field is not focused, so tapping a letter does not open the phone's own keyboard.
  const put = (text: string, from = field.selectionStart ?? 0) => field.setRangeText(text, from, field.selectionEnd ?? 0, "end");
  const erase = () => put("", field.selectionStart === field.selectionEnd ? Math.max(0, (field.selectionStart ?? 0) - 1) : undefined);
  const row = h("div", { class: "keys", dir: course.pack.rtl ? "rtl" : "ltr", role: "group", "aria-label": "Huruf untuk diketuk", hidden: !keys.length },
    ...keys.map((key) => button(foreign(course.pack, key), () => put(key))), course.pack.needs_reading ? button("Hapus huruf", erase) : null);
  const { language } = course.unit;
  return {
    el: h("div", {}, h("div", { class: "postcard" },
      h("div", { class: "postmark", "aria-hidden": "true" }, image(`${language}-sight-1`), h("small", {}, worldOf(language).city)), field), row),
    value: () => field.value.trim(),
    lock: () => {
      field.readOnly = true;
      row.hidden = true;
    },
  };
}

function tiles(course: Course, words: string[]): Input {
  const dir = course.pack.rtl ? "rtl" : "ltr";
  const line = h("div", { class: "tiles line", dir, role: "group", "aria-label": "Susunanmu" });
  const bank = h("div", { class: "tiles", dir, role: "group", "aria-label": "Kata yang tersedia" });
  bank.append(...words.map((word) => {
    const b = button(h("span", { class: "good" }, image(`${course.unit.language}-thing-tile`), foreign(course.pack, word)), () => {
      (b.parentElement === bank ? line : bank).append(b);
      b.focus({ preventScroll: true });
    });
    b.dataset.word = word;
    return b;
  }));
  const chosen = () => [...line.querySelectorAll("button")];
  return {
    el: h("div", {}, line, bank),
    value: () => chosen().map((b) => b.dataset.word).join(" "),
    lock: () => [line, bank].forEach((row) => row.querySelectorAll("button").forEach((b) => (b.disabled = true))),
  };
}

/** The learner chooses what to say. Opening the translation counts as help. */
function dialog({ course, body, stage, finish }: Scene): void {
  const { pack, unit } = course;
  let helped = false;
  const log = h("ol", { class: "talk", "aria-live": "polite" });
  const replies = h("div", { class: "replies" });
  const talk = h("div", { class: "no-meaning" }, log, replies);
  const help = button(labelled("info", "Tampilkan artinya"), () => {
    helped = true;
    talk.classList.remove("no-meaning");
    help.hidden = true;
  });
  body.append(title("Dialog"), h("p", {}, mixed(unit.dialog.scene)), help, talk);

  const words = (line: Line) => [foreign(pack, line.text), reading(line), h("small", { class: "arti" }, line.meaning)];
  const clip = (line: Line, id: string): Clip => ({ course, line: `dialog-${id}`, text: line.text });
  const say = (line: Line, id: string, mine: boolean) => {
    const bubble = h("li", { class: mine ? "mine" : "theirs" },
      h("span", { class: "hidden" }, mine ? "Kamu: " : "Lawan bicara: "),
      h("div", {}, ...words(line)),
      soundButton(clip(line, id), "Dengar", "sound small"));
    log.append(bubble);
    bubble.scrollIntoView({ block: "nearest" });
    return autoplay(clip(line, id));
  };
  function enter(turn: Turn): void {
    stage.persona(faceOf(turn.mood));
    void say(turn, turn.id, false);
    if (!turn.replies.length) {
      replies.replaceChildren(h("div", { class: "actions" }, button("Selesai", () => finish(true, helped), "primary")));
      return;
    }
    replies.replaceChildren(
      h("p", { class: "kicker" }, turn.replies.length > 1 ? "Pilih jawabanmu" : "Giliranmu"),
      ...turn.replies.map((r, i) => {
        const b = h("button", { type: "button", click: async () => {
          replies.replaceChildren();
          stage.persona("listening");
          await say(r, `${turn.id}-${i + 1}`, true);
          if (body.isConnected) enter(node(r.next));
        } }, ...words(r));
        return b;
      }));
    replies.scrollIntoView({ block: "nearest" });
  }
  const node = (id: string) => unit.dialog.nodes.find((n) => n.id === id)!;
  enter(node(unit.dialog.start));
}
