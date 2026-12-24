export interface Pack {
  name: string;
  tag: string;
  rtl: boolean;
  needs_reading: boolean;
  voices: [variety: string, locales: string[]][];
}
/** Anything that can be shown and heard. */
export interface Line {
  text: string;
  reading: string | null;
  meaning: string;
}
export interface Item extends Line {
  id: string;
  mood: string | null;
  variety: string;
  speaker: string;
  words: string[];
}
export interface Task {
  id: string;
  item: string;
  kind: "choose" | "order" | "type";
  prompt: string;
  context: string | null;
  options: string[];
  options_indonesian: boolean;
  answers: string[];
  hint: string;
  why: string;
}
export interface Reply extends Line {
  mood: string;
  next: string;
}
export interface Turn extends Line {
  id: string;
  mood: string;
  replies: Reply[];
}
export interface Story {
  title: string;
  text: string[];
  photo: { file: string; alt: string; author: string; license: string; license_url: string; source: string } | null;
  sources: { name: string; url: string }[];
  question: { prompt: string; options: string[]; answer: string; hint: string; why: string };
}
export interface Fact {
  id: string;
  name: string;
  text: string;
  sources: Story["sources"];
}
export interface Thing extends Line {
  id: string;
  words: string[];
}
export interface Course {
  pack: Pack;
  pace: { stretch: number; pause_ms: number };
  /** Letters to tap per typed exercise, for phones without that keyboard. */
  keys: Record<string, string[]>;
  unit: {
    id: string;
    language: string;
    status: string;
    level: string;
    title: string;
    goal: string;
    persona: string;
    companion: string;
    items: Item[];
    note: { item: string; title: string; body: string };
    story: Story;
    place: { district: string; sights: Fact[]; secrets: Fact[]; objects: Thing[] };
    exercises: Task[];
    dialog: { scene: string; start: string; nodes: Turn[] };
  };
}

/** The rest mirrors what the learning core returns as JSON. */
export interface Today {
  next: "review" | "lesson" | "rest";
  due: number;
  deferred: number;
  lesson: { unit: string; part: number; parts: number; new_items: number; story: boolean; dialog: boolean } | null;
  wait_days: number | null;
}
export type Screen = { unit: string; done: number; total: number } & (
  | { screen: "meet"; item: string }
  | { screen: "note" }
  | { screen: "listen"; item: string; choices: string[] }
  | { screen: "recall"; item: string; choices: string[] }
  | { screen: "exercise"; item: string; exercise: string }
  | { screen: "story" }
  | { screen: "dialog" }
);
export interface Known {
  unit: string;
  item: string;
  strength: "new" | "growing" | "lasting";
  due_in: number;
}
export interface Stop {
  unit: string;
  kind: "sentences" | "story" | "dialog";
  done: number;
  total: number;
  /** Day on which it was finished. */
  finished: number | null;
}
