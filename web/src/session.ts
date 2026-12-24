import { Exercise, type Learner } from "./pkg/core.js";
import { autoplay, silence, soundButton, soundPair, type Clip } from "./sound.js";
import type { Course, Item, Known, Line, Screen, Task, Turn } from "./types.js";
import { button, foreign, h, icon, inDays, mixed, reading, variety } from "./ui.js";

export interface App {
  learner: Learner;
  view: HTMLElement;
  course(unit: string): Course;
  now(): number;
  save(): void;
  /** Back to the start screen. */
  home(): void;
}

/** Runs the session the core has started, one screen at a time. */
export function runSession(app: App, language: string): void {
  const practised = new Set<string>();

  function show(): void {
    silence();
    const text = app.learner.screen();
    if (!text) return summary();
    const screen: Screen = JSON.parse(text);
    if ("item" in screen) practised.add(`${screen.unit}/${screen.item}`);
    const body = h("div", { class: "screen" });
    const bar = h("div", { class: "bar", role: "progressbar", "aria-label": "Kemajuan sesi", "aria-valuemin": "0", "aria-valuemax": String(screen.total), "aria-valuenow": String(screen.done) }, h("i"));
    bar.style.setProperty("--done", `${(100 * screen.done) / screen.total}%`);
    app.view.replaceChildren(
      h("div", { class: "session" },
        h("div", { class: "session-top" }, h("button", { type: "button", class: "quiet", "aria-label": "Berhenti dulu", click: leave }, icon("close")), bar),
        body));
    let left = false;
    const finish = (correct = true, helped = false) => {
      if (left) return;
      left = true;
      app.learner.finish(crypto.randomUUID(), app.now(), correct, helped);
      app.save();
      show();
    };
    const course = app.course(screen.unit);
    switch (screen.screen) {
      case "meet": meet(course, itemOf(course, screen.item), body, finish); break;
      case "note": note(course, body, finish); break;
      case "listen": listen(course, screen.item, screen.choices, body, finish); break;
      case "recall": recall(course, screen.item, screen.choices, body, finish); break;
      case "exercise": exercise(course, course.unit.exercises.find((e) => e.id === screen.exercise)!, body, finish); break;
      case "dialog": dialog(course, body, finish); break;
    }
    body.querySelector<HTMLElement>("h1")?.focus({ preventScroll: true });
    scrollTo(0, 0);
  }

  function leave(): void {
    silence();
    app.home();
  }

  function summary(): void {
    const known: Known[] = JSON.parse(app.learner.progress(language, app.now()));
    const rows = known.filter((k) => practised.has(`${k.unit}/${k.item}`)).sort((a, b) => a.due_in - b.due_in);
    app.view.replaceChildren(
      h("div", { class: "session" },
        h("div", { class: "screen" },
          title("Sesi selesai"),
          h("p", {}, "Yang kamu jawab tanpa bantuan diulang lebih lama lagi. Kamu tidak perlu mengingat jadwalnya."),
          h("ul", { class: "rows" }, ...rows.map((k) => {
            const course = app.course(k.unit);
            return h("li", {}, h("span", {}, foreign(course.pack, itemOf(course, k.item).text)), h("span", { class: "when" }, inDays(k.due_in)));
          })),
          h("div", { class: "actions" }, button("Selesai", leave, "primary")))));
    app.view.querySelector<HTMLElement>("h1")?.focus({ preventScroll: true });
    scrollTo(0, 0);
  }

  show();
}

type Finish = (correct?: boolean, helped?: boolean) => void;

export const itemOf = (course: Course, id: string): Item => course.unit.items.find((i) => i.id === id)!;
export const clipOf = (course: Course, item: Item): Clip => ({ course, line: item.id, text: item.text, variety: item.variety });

const title = (text: string | Node, kind = "") => h("h1", { tabindex: "-1", class: kind }, text);

function meet(course: Course, item: Item, body: HTMLElement, finish: Finish): void {
  const clip = clipOf(course, item);
  body.append(
    h("p", { class: "kicker" }, "Baru ", variety(item.variety)),
    title(foreign(course.pack, item.text), "word"),
    reading(item) ?? "",
    h("p", { class: "meaning" }, item.meaning),
    soundPair(clip),
    h("div", { class: "actions" }, button("Lanjut", () => finish(), "primary")));
  void autoplay(clip);
}

function note(course: Course, body: HTMLElement, finish: Finish): void {
  const { note } = course.unit;
  body.append(
    h("p", { class: "kicker" }, "Catatan"),
    title(note.title),
    h("p", { class: "note" }, mixed(note.body)),
    h("div", { class: "actions" }, button("Lanjut", () => finish(), "primary")));
}

function listen(course: Course, id: string, choices: string[], body: HTMLElement, finish: Finish): void {
  const item = itemOf(course, id);
  const written = h("p", { class: "context", hidden: true }, foreign(course.pack, item.text), reading(item));
  question({
    course, item, body, finish,
    head: [title("Apa artinya?"), soundPair(clipOf(course, item)), written],
    input: choice(choices.map((c) => ({ value: c, label: itemOf(course, c).meaning }))),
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

function recall(course: Course, id: string, choices: string[], body: HTMLElement, finish: Finish): void {
  const item = itemOf(course, id);
  const input = choice(choices.map((c) => {
    const other = itemOf(course, c);
    return { value: c, label: h("span", {}, foreign(course.pack, other.text), reading(other)) };
  }), course.pack.rtl);
  question({
    course, item, body, finish,
    head: [h("p", { class: "kicker" }, "Bagaimana mengatakannya?"), title(item.meaning)],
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

function exercise(course: Course, task: Task, body: HTMLElement, finish: Finish): void {
  const { pack } = course;
  const text = task.answers[0] ?? "";
  question({
    course, item: itemOf(course, task.item), body, finish,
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
  item: Item;
  body: HTMLElement;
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
  const help = button(q.hintLabel, () => step(q.exercise.help(), true));
  const actions = h("div", { class: "actions" }, h("button", { class: "primary", type: "submit" }, "Periksa"), help);
  let answered = false;

  function step(result: string, asked: boolean): void {
    if (result === "hint") {
      help.hidden = true;
      feedback.className = "feedback hint";
      feedback.replaceChildren(h("strong", {}, asked ? "" : "Belum tepat. "), q.hint());
      return;
    }
    answered = true;
    const { correct, helped, marks_missing } = q.exercise;
    feedback.className = `feedback ${correct ? "right" : "shown"}`;
    const lead = !correct ? "Jawabannya: " : marks_missing ? "Benar. Perhatikan tandanya: " : "Benar.";
    feedback.replaceChildren(
      h("p", {}, h("strong", {}, lead), !correct || marks_missing ? q.answer : null),
      ...(q.why ? [h("p", {}, q.why)] : []),
      soundButton(clipOf(q.course, q.item), "Dengar kalimatnya") ?? "");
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
        feedback.replaceChildren("Isi jawabanmu dulu.");
      },
    }, q.input.el, feedback, actions));
}

function choice(options: { value: string; label: string | Node }[], rtl = false): Input & { drop(value: string): void } {
  const set = h("fieldset", { class: "choices", dir: rtl ? "rtl" : "ltr" }, h("legend", { class: "hidden" }, "Pilihan"));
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
  return {
    el: h("div", {}, field, row),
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
    const b = button(foreign(course.pack, word), () => {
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
function dialog(course: Course, body: HTMLElement, finish: Finish): void {
  const { pack, unit } = course;
  let helped = false;
  const log = h("ol", { class: "talk", "aria-live": "polite" });
  const replies = h("div", { class: "replies" });
  const talk = h("div", { class: "no-meaning" }, log, replies);
  const help = button("Tampilkan artinya", () => {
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
