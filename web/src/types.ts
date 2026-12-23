export interface Pack {
  name: string;
  tag: string;
  rtl: boolean;
  needs_reading: boolean;
  voices: [variety: string, locales: string[]][];
}
export interface Item {
  id: string;
  text: string;
  reading: string | null;
  meaning: string;
  mood: string | null;
  variety: string;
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
export interface Reply {
  text: string;
  reading: string | null;
  meaning: string;
  mood: string;
  next: string;
}
export interface Turn {
  id: string;
  text: string;
  reading: string | null;
  meaning: string;
  mood: string;
  replies: Reply[];
}
export interface Course {
  pack: Pack;
  pace: { stretch: number; pause_ms: number };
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
    note: { title: string; body: string };
    exercises: Task[];
    dialog: { scene: string; start: string; nodes: Turn[] };
  };
}
