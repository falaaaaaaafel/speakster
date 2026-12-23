import { Exercise, type Learner } from "./pkg/core.js";
import type { Course, Reply, Task, Turn } from "./types.js";
import { byId, display, foreign, h, mixed } from "./ui.js";

export const now = () => Date.now() / 86_400_000;

/** Slowest answer so far, from tap to finished screen update. */
export const timing = { worst: 0, count: 0 };

export function renderExercise(course: Course, index: number, learner: Learner, save: () => void, go: (i: number) => void): void {
  const box = byId("exercise");
  const { pack, unit } = course;
  const task = unit.exercises[index];
  if (!task) return renderSummary(course, learner, () => go(0));

  const exercise = new Exercise(task.answers);
  const input = answerInput(course, task);
  const feedback = h("div", { class: "feedback", role: "status" });
  const check = h("button", { class: "primary", type: "submit" }, "Periksa");
  const hint = h("button", { type: "button", click: () => step(exercise.help(), true) }, "Beri petunjuk");
  const form = h(
    "form",
    {
      submit: (e) => {
        e.preventDefault();
        const typed = input.value();
        if (!typed) {
          feedback.replaceChildren("Isi jawabanmu dulu.");
          return;
        }
        const start = performance.now();
        step(exercise.answer(typed), false);
        void box.offsetHeight;
        timing.worst = Math.max(timing.worst, performance.now() - start);
        timing.count += 1;
      },
    },
    h("p", { class: "count" }, `Soal ${index + 1} dari ${unit.exercises.length}`),
    h("h3", {}, mixed(task.prompt)),
    task.context ? h("p", { class: "context", lang: pack.tag, dir: pack.rtl ? "rtl" : "ltr" }, foreign(pack, task.context)) : null,
    input.el,
    feedback,
    h("div", { class: "actions" }, check, hint),
  );

  function step(result: string, asked: boolean): void {
    if (result === "hint") {
      hint.hidden = true;
      feedback.className = "feedback hint";
      feedback.replaceChildren(h("strong", {}, asked ? "Petunjuk. " : "Belum tepat. "), mixed(task!.hint));
      return;
    }
    const solved = result === "solved";
    feedback.className = `feedback ${solved ? "right" : "shown"}`;
    const lead = !solved ? "Jawabannya: " : exercise.marks_missing ? "Benar. Perhatikan tandanya: " : "Benar. ";
    feedback.replaceChildren(
      h("p", {}, h("strong", {}, lead), !solved || exercise.marks_missing ? answerText(course, task!) : null),
      h("p", {}, mixed(task!.why)),
    );
    learner.record(crypto.randomUUID(), `${unit.id}/${task!.item}`, now(), exercise);
    save();
    input.lock();
    const next = h("button", { class: "primary", type: "button", click: () => go(index + 1) }, "Lanjut");
    form.querySelector(".actions")!.replaceChildren(next);
    next.focus({ preventScroll: true });
  }

  box.replaceChildren(form);
}

function answerText(course: Course, task: Task): HTMLElement {
  const text = task.answers[0] ?? "";
  return task.options_indonesian ? h("span", {}, text) : foreign(course.pack, text);
}

interface Input {
  el: HTMLElement;
  value(): string;
  lock(): void;
}

function answerInput(course: Course, task: Task): Input {
  const { pack } = course;
  const dir = pack.rtl && !task.options_indonesian ? "rtl" : "ltr";
  if (task.kind === "type") {
    const field = h("input", {
      id: "answer", type: "text", dir: "auto", lang: pack.tag, "aria-label": "Jawabanmu",
      autocomplete: "off", autocapitalize: "off", autocorrect: "off", spellcheck: "false", enterkeyhint: "done",
    });
    return { el: field, value: () => field.value.trim(), lock: () => (field.readOnly = true) };
  }
  if (task.kind === "choose") {
    const set = h("fieldset", { class: "choices", dir }, h("legend", { class: "hidden" }, "Pilihan"));
    task.options.forEach((option, i) =>
      set.append(
        h("label", {},
          h("input", { type: "radio", name: "choice", value: option, id: `choice-${i}` }),
          task.options_indonesian ? h("span", {}, option) : foreign(pack, option)),
      ),
    );
    return {
      el: set,
      value: () => set.querySelector<HTMLInputElement>("input:checked")?.value ?? "",
      lock: () => (set.disabled = true),
    };
  }
  const line = h("div", { class: "tiles line", dir, role: "group", "aria-label": "Susunanmu" });
  const bank = h("div", { class: "tiles", dir, role: "group", "aria-label": "Kata yang tersedia" });
  const tile = (word: string) => {
    const b: HTMLButtonElement = h("button", {
      type: "button",
      click: () => {
        (b.parentElement === bank ? line : bank).append(b);
        b.focus({ preventScroll: true });
      },
    }, foreign(pack, word));
    b.dataset.word = word;
    return b;
  };
  bank.append(...task.options.map(tile));
  const buttons = () => [...line.querySelectorAll("button")];
  return {
    el: h("div", {}, line, bank),
    value: () => buttons().map((b) => b.dataset.word).join(" "),
    lock: () => [line, bank].forEach((r) => r.querySelectorAll("button").forEach((b) => (b.disabled = true))),
  };
}

function renderSummary(course: Course, learner: Learner, restart: () => void): void {
  const due: Record<string, number> = JSON.parse(learner.due_in_days(now()));
  const { pack, unit } = course;
  const when = (days: number | undefined) =>
    days === undefined ? "belum dilatih" : days < 1.5 ? "besok" : `${Math.round(days)} hari lagi`;
  byId("exercise").replaceChildren(
    h("h3", {}, "Unit selesai. Ini jadwal ulangnya."),
    h("p", {}, "Yang kamu jawab tanpa bantuan diulang lebih lama lagi."),
    h("ul", { class: "due" },
      ...unit.items.map((item) =>
        h("li", {}, foreign(pack, item.text), h("span", {}, when(due[`${unit.id}/${item.id}`]))))),
    h("div", { class: "actions" }, h("button", { type: "button", click: restart }, "Ulangi soal")),
  );
}

export function renderDialog(course: Course): void {
  const { pack, unit } = course;
  const log = byId("dialog-log");
  const replies = byId("dialog-replies");
  byId("dialog-scene").replaceChildren(mixed(unit.dialog.scene));
  log.replaceChildren();
  const line = (t: Turn | Reply) => [
    foreign(pack, t.text),
    t.reading && display.reading ? h("small", { class: "reading" }, t.reading) : null,
    h("small", {}, t.meaning),
  ];
  const say = (t: Turn | Reply, mine: boolean) =>
    log.append(
      h("li", { class: mine ? "mine" : "theirs" },
        h("span", { class: "hidden" }, mine ? "Kamu: " : "Lawan bicara: "),
        ...line(t)),
    );
  const enter = (id: string) => {
    const node = unit.dialog.nodes.find((n) => n.id === id);
    if (!node) return;
    say(node, false);
    replies.replaceChildren(
      ...node.replies.map((r) =>
        h("button", { type: "button", click: () => { say(r, true); enter(r.next); } },
          ...line(r))),
    );
    if (!node.replies.length)
      replies.append(h("button", { type: "button", click: () => renderDialog(course) }, "Mulai lagi, pilih jawaban lain"));
  };
  enter(unit.dialog.start);
}
