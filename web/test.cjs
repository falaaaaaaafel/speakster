// Plays the built app in a phone-sized browser: all five languages, from the first lesson to a
// review days later. Usage: node web/test.cjs [screenshot folder] [path to axe.min.js]
// Needs playwright and a finished `sh web/build.sh`.
const { chromium } = require("playwright");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const http = require("node:http");
const path = require("node:path");

const [shots, axe] = process.argv.slice(2);
const dist = path.join(__dirname, "dist");
const courses = JSON.parse(fs.readFileSync(path.join(__dirname, "src/pkg/units.json"), "utf8"));
const types = { ".html": "text/html", ".js": "text/javascript", ".css": "text/css", ".mp3": "audio/mpeg" };
const server = http.createServer((req, res) => {
  const file = path.join(dist, req.url === "/" ? "index.html" : decodeURIComponent(req.url.split("?")[0]));
  if (!file.startsWith(dist) || !fs.existsSync(file)) return res.writeHead(404).end();
  res.writeHead(200, { "content-type": types[path.extname(file)] ?? "application/octet-stream" }).end(fs.readFileSync(file));
});
const DAY = 86_400_000;
const plain = (s) => s.replace(/\s+/g, " ").trim();

async function open(browser, origin, { quiet = true, ...options } = {}) {
  const context = await browser.newContext({ viewport: { width: 360, height: 740 }, hasTouch: true, isMobile: true, timezoneId: "Asia/Jakarta", ...options });
  // Web fonts are only needed for pictures.
  if (!shots) await context.route(/fonts\.(googleapis|gstatic)\.com/, (r) => r.abort());
  const page = await context.newPage();
  page.problems = [];
  page.on("pageerror", (e) => page.problems.push(String(e)));
  if (quiet) await page.addInitScript(() => localStorage.getItem("speakster.settings.v1") ?? localStorage.setItem("speakster.settings.v1", '{"sound":{"auto":false}}'));
  await page.clock.setFixedTime(new Date("2027-01-04T09:00:00+07:00"));
  await page.goto(origin);
  await page.waitForSelector("body[data-ready]");
  return page;
}

const seen = new Set();
/** Layout and accessibility, once per kind of screen, language direction and theme. */
async function inspect(page, name) {
  for (const width of [320, 360]) {
    await page.setViewportSize({ width, height: 740 });
    const wide = await page.evaluate(() => document.scrollingElement.scrollWidth - innerWidth);
    assert.ok(wide <= 0, `${name} is ${wide}px too wide at ${width}px`);
  }
  if (seen.has(name)) return;
  seen.add(name);
  if (axe) {
    // Axe judges one scroll position, where the sticky menu may cover part of a button.
    const still = await page.addStyleTag({ content: "#nav { position: static !important }" });
    for (const theme of ["light", "dark"]) {
      await page.evaluate((t) => (document.documentElement.dataset.theme = t), theme);
      if (!(await page.evaluate(() => "axe" in window))) await page.addScriptTag({ path: axe });
      const { violations } = await page.evaluate(() => axe.run({ runOnly: ["wcag2a", "wcag2aa", "wcag21a", "wcag21aa", "wcag22aa", "best-practice"] }));
      for (const v of violations) page.problems.push(`${name} (${theme}): ${v.id}: ${v.nodes.map((n) => n.target + " " + (n.any[0]?.message ?? "")).slice(0, 3).join(" | ")}`);
    }
    await page.evaluate(() => delete document.documentElement.dataset.theme);
    await still.evaluate((e) => e.remove());
  }
  if (shots) await page.screenshot({ path: path.join(shots, `${name}.png`), fullPage: true });
}

/** Reads the screen the way a learner does and says what is right. */
async function solve(page, unit) {
  const heading = plain(await page.locator("main h1").textContent());
  const task = unit.exercises.find((e) => plain(e.prompt) === heading);
  if (task) return { kind: task.kind, right: task.answers[0], task };
  if (heading === "Apa artinya?") {
    const text = plain(await page.locator(".context .foreign").textContent());
    return { kind: "listen", right: unit.items.find((i) => plain(i.text) === text).id };
  }
  const options = await page.locator(".choices input").evaluateAll((all) => all.map((i) => i.value));
  return { kind: "recall", right: unit.items.find((i) => i.meaning === heading && options.includes(i.id)).id };
}

async function answer(page, { kind, right, task }) {
  if (kind === "type") {
    // Without its own keyboard a phone can still answer, by tapping letters.
    const strip = (s) => s.normalize("NFC").replace(/[\u064b-\u0652]/g, "");
    if (/[\u0600-\u06ff]/.test(right)) for (const c of strip(right)) await page.locator(".keys button").filter({ hasText: new RegExp(`^${c}$`) }).click();
    else await page.locator("#answer").fill(right);
    return;
  }
  if (kind !== "order") return page.locator(`.choices input[value="${CSS_escape(right)}"]`).check();
  const letters = (s) => s.toLowerCase().replace(/[^\p{L}\p{M}]/gu, "");
  let rest = letters(right);
  const words = [...task.options];
  while (words.length) {
    const i = words.findIndex((w) => rest.startsWith(letters(w)));
    assert.ok(i >= 0, `cannot build ${right}`);
    const [word] = words.splice(i, 1);
    rest = rest.slice(letters(word).length);
    await page.locator(`.tiles:not(.line) button[data-word="${CSS_escape(word)}"]`).click();
  }
}
const CSS_escape = (s) => s.replace(/["\\]/g, "\\$&");

/** Plays one session. `miss` names a kind to get wrong until the answer is shown. */
async function session(page, course, { miss, label }) {
  const { unit, pack } = course;
  const kinds = [];
  let missed = false;
  for (let guard = 0; guard < 60; guard++) {
    const heading = plain(await page.locator("main h1").textContent());
    if (heading === "Sesi selesai") {
      await inspect(page, `${label}-summary`);
      await page.getByRole("button", { name: "Selesai" }).click();
      return kinds;
    }
    if (heading === "Dialog") {
      kinds.push("dialog");
      await inspect(page, `${label}-dialog`);
      await page.getByRole("button", { name: "Tampilkan artinya" }).click();
      while (!(await page.getByRole("button", { name: "Selesai", exact: true }).isVisible())) await page.locator(".replies > button").last().click();
      await inspect(page, `${label}-dialog-end`);
      await page.getByRole("button", { name: "Selesai", exact: true }).click();
      continue;
    }
    if (!(await page.locator("form").count())) {
      kinds.push((await page.locator(".note").count()) ? "note" : "meet");
      await inspect(page, `${label}-${kinds.at(-1)}`);
      await page.getByRole("button", { name: "Lanjut" }).click();
      continue;
    }
    const q = await solve(page, unit);
    kinds.push(q.kind);
    await inspect(page, `${label}-${q.kind}`);
    if (q.kind === miss && !missed) {
      missed = true;
      await page.locator("form").getByRole("button").filter({ hasText: /petunjuk|tulisannya/ }).click();
      assert.ok(await page.locator(".feedback.hint").isVisible());
      await inspect(page, `${label}-hint`);
      if (q.kind === "type") await page.locator("#answer").fill("x");
      else if (q.kind === "order") await page.locator(".tiles:not(.line) button").last().click();
      else await page.locator(`.choices input:enabled:not([value="${CSS_escape(q.right)}"])`).first().check();
      await page.getByRole("button", { name: "Periksa" }).click();
      assert.match(await page.locator(".feedback").textContent(), /Jawabannya/);
      await inspect(page, `${label}-shown`);
    } else {
      await answer(page, q);
      await page.getByRole("button", { name: "Periksa" }).click();
      assert.match(await page.locator(".feedback").textContent(), /Benar/, `${unit.id} ${heading}`);
    }
    await page.getByRole("button", { name: "Lanjut" }).click();
  }
  throw new Error(`${pack.name}: the session never ends`);
}

const heading = async (page) => plain(await page.locator("main h1").textContent());

async function wholeCourse(browser, origin, course) {
  const { pack, unit } = course;
  const label = unit.id.slice(0, 2);
  const page = await open(browser, origin);
  await inspect(page, "welcome");
  await page.locator(".greetings button").filter({ hasText: pack.name }).click();
  await inspect(page, `${label}-today`);
  assert.match(await heading(page), /bagian 1 dari 2/);

  await page.getByRole("button", { name: "Mulai pelajaran" }).click();
  const first = await session(page, course, { miss: "order", label });
  // Nine sentences pass the daily limit of eight, seven do not.
  const full = unit.items.length > 8;
  const next = full ? "Cukup untuk hari ini" : `${unit.title}, bagian 2 dari 2`;
  assert.equal(await heading(page), next);
  await inspect(page, `${label}-between`);
  await page.reload();
  assert.equal(await heading(page), next, "progress survives a reload");
  await page.getByRole("button", { name: full ? /^Lanjut: / : "Mulai pelajaran" }).click();
  const second = await session(page, course, { miss: "none", label });
  const all = [...first, ...second];
  assert.equal(all.filter((k) => k === "meet").length, unit.items.length);
  assert.equal(all.filter((k) => k === "note").length, 1);
  assert.equal(all.filter((k) => k === "dialog").length, 1);
  assert.equal(await heading(page), "Cukup untuk hari ini");

  await page.clock.setFixedTime(new Date(new Date("2027-01-04T00:05:00+07:00").getTime() + 40 * DAY));
  await page.reload();
  assert.equal(await heading(page), `${unit.items.length + 1} ulangan untuk hari ini`);
  await page.getByRole("button", { name: "Mulai mengulang" }).click();
  const review = await session(page, course, { miss: "recall", label });
  assert.ok(review.length >= unit.items.length + 1);
  assert.equal(await heading(page), "Cukup untuk hari ini");

  await page.getByRole("button", { name: "Kemajuan" }).click();
  assert.equal(await page.locator(".rows li").count(), unit.items.length);
  await inspect(page, `${label}-progress`);
  await page.getByRole("button", { name: "Pengaturan" }).click();
  await inspect(page, `${label}-settings`);
  await page.context().close();
  return page.problems.map((p) => `${pack.name}: ${p}`);
}

async function backup(browser, origin) {
  const one = await open(browser, origin);
  await one.locator(".greetings button").first().click();
  await one.getByRole("button", { name: "Mulai pelajaran" }).click();
  await session(one, courses[0], { miss: "none", label: "backup" });
  await one.getByRole("button", { name: "Pengaturan" }).click();
  await one.getByRole("button", { name: "Salin cadangan" }).click();
  const text = await one.locator("#backup").inputValue();

  const two = await open(browser, origin);
  await two.locator(".greetings button").first().click();
  await two.getByRole("button", { name: "Pengaturan" }).click();
  await two.locator("#backup").fill("bukan cadangan");
  await two.getByRole("button", { name: "Masukkan cadangan" }).click();
  await two.getByText("tidak berubah").waitFor();
  await two.locator("#backup").fill(text);
  await two.getByRole("button", { name: "Masukkan cadangan" }).click();
  await two.getByText(/jawaban ditambahkan/).waitFor();
  await two.reload();
  assert.equal(await heading(two), "Cukup untuk hari ini", "the backup is kept");
  await two.getByRole("button", { name: "Pengaturan" }).click();
  await two.getByRole("button", { name: "Hapus semua kemajuan" }).click();
  await two.getByRole("button", { name: "Ya, hapus" }).click();
  await two.reload();
  assert.match(await heading(two), /bagian 1/, "erased");
  await two.evaluate(() => localStorage.setItem("speakster.log.v1", "{rusak"));
  await two.reload();
  assert.match(await heading(two), /bagian 1/, "a broken log does not stop the app");
  assert.equal(await two.evaluate(() => localStorage.getItem("speakster.log.v1.broken")), "{rusak");
  return [...one.problems, ...two.problems];
}

/** Recordings play, the dialog waits for them, and nothing depends on storage or the keyboard. */
async function soundAndKeys(browser, origin) {
  const page = await open(browser, origin, { quiet: false });
  await page.evaluate(() => {
    window.played = [];
    const play = HTMLMediaElement.prototype.play;
    HTMLMediaElement.prototype.play = function () {
      window.played.push(this.src.split("/audio/")[1]);
      return play.call(this);
    };
  });
  const recorded = fs.readFileSync(path.join(dist, "pkg/audio.js"), "utf8");
  const course = courses.find((c) => recorded.includes(`${c.unit.id}/${c.unit.items[0].id}"`));
  if (!course) return ["no recordings to test"];
  await page.locator(".greetings button").filter({ hasText: course.pack.name }).focus();
  await page.keyboard.press("Enter");
  await page.getByRole("button", { name: "Mulai pelajaran" }).focus();
  await page.keyboard.press("Enter");
  await page.getByRole("button", { name: "Tempo asli" }).click();
  const id = `${course.unit.id}/${course.unit.items[0].id}`;
  assert.deepEqual(await page.evaluate(() => window.played), [`${id}.mp3`, `${id}-asli.mp3`]);
  assert.ok(await page.locator(".sound.on").isVisible());
  await page.locator(".sound.on").waitFor({ state: "detached", timeout: 15_000 });
  return page.problems;
}

(async () => {
  await new Promise((r) => server.listen(0, "127.0.0.1", r));
  const origin = `http://127.0.0.1:${server.address().port}/`;
  const browser = await chromium.launch({ args: ["--autoplay-policy=no-user-gesture-required"] });
  const safe = (run) => run.catch((e) => [e.stack.split("\n").slice(0, 6).join("\n")]);
  const runs = [...courses.map((c) => [c.pack.name, safe(wholeCourse(browser, origin, c))]), ["cadangan", safe(backup(browser, origin))], ["suara", safe(soundAndKeys(browser, origin))]];
  let failed = false;
  for (const [name, run] of runs) {
    const problems = await run;
    failed ||= problems.length > 0;
    console.log(problems.length ? `FAILED ${name}\n  ${[...new Set(problems)].join("\n  ")}` : `ok ${name}`);
  }
  await browser.close();
  server.close();
  process.exitCode = failed ? 1 : 0;
})();
