/** Storage can be missing or refused; the lessons still work without it. */
export let kept = true;

export function read(key: string): string {
  try {
    return localStorage.getItem(key) ?? "";
  } catch {
    kept = false;
    return "";
  }
}

export function write(key: string, value: string): void {
  try {
    localStorage.setItem(key, value);
  } catch {
    kept = false;
  }
}
