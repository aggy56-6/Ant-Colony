// node tools/preview/ui/render.mjs shots.json outDir [--backdrop image.png]     pictures, and what is wrong with their text
// node tools/preview/ui/render.mjs shots.json --check                           only what is wrong, a few shots a second
// Draws exported ScreenGui trees the way Roblox lays them out, close enough to judge spacing, overflow and colour.
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { createRequire } from "node:module";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
const here = dirname(fileURLToPath(import.meta.url)), modules = join(here, "../node_modules");
const require = createRequire(import.meta.url);
let chromium;
for (const p of ["playwright", "/opt/node22/lib/node_modules/playwright"]) try { ({ chromium } = require(p)); break; } catch {}
const clear = process.argv.includes("--clear"); // transparent and four times as fine, for tools/pictures
const check = process.argv.includes("--check");
const [, , input, outDir, , backdrop] = process.argv.filter(a => a !== "--clear" && a !== "--check" && !a.startsWith("--zoom="));
const shots = JSON.parse(readFileSync(input, "utf8"));
if (!check) mkdirSync(outDir, { recursive: true });
const files = {
  "/three.module.min.js": ["text/javascript", readFileSync(join(modules, "three/build/three.module.min.js"))],
  "/studs.js": ["text/javascript", readFileSync(join(here, "../studs.js"))],
  "/page.js": ["text/javascript", readFileSync(join(here, "page.js"))],
  "/fredoka.woff2": ["font/woff2", readFileSync(join(modules, "@fontsource/fredoka-one/files/fredoka-one-latin-400-normal.woff2"))],
  "/nunito.woff2": ["font/woff2", readFileSync(join(modules, "@fontsource/nunito/files/nunito-latin-800-normal.woff2"))],
};
if (backdrop) files["/backdrop.png"] = ["image/png", readFileSync(backdrop)];
for (let i = 1; i < 100; i++) try { files[`/sheet_${i}.png`] = ["image/png", readFileSync(join(here, `../../../assets/pictures/sheet_${i}.png`))]; } catch { break; }
const html = `<!doctype html><meta charset="utf-8"><style>
@font-face{font-family:Fredoka;src:url(/fredoka.woff2)} @font-face{font-family:Nunito;src:url(/nunito.woff2)}
*{box-sizing:border-box} body{margin:0;overflow:hidden} #stage{position:relative;overflow:hidden;background:${backdrop ? "url(/backdrop.png) center/cover" : "linear-gradient(#8ec9e8 0,#cfe9ee 38%,#7fb85a 38.2%,#4f8d3c 100%)"}}
.n{position:absolute} .t{position:absolute;inset:0;display:flex;white-space:pre;paint-order:stroke fill}
</style><div id="stage"></div><script src="/studs.js"></script><script type="module" src="/page.js"></script>`;
const browser = await chromium.launch({ args: ["--use-gl=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"] });
const zoom = process.argv.find(a => a.startsWith("--zoom="))?.slice(7); // how a sharp phone screen shows it
const page = await browser.newPage({ deviceScaleFactor: clear ? 4 : Number(zoom ?? 1) });
page.on("pageerror", e => { console.error("page:", e.message); process.exit(1); });
page.on("console", m => { if (!m.text().includes("GL Driver")) console.log(m.text()); });
await page.route("http://preview/**", r => {
  const f = files[new URL(r.request().url()).pathname];
  return r.fulfill(f ? { contentType: f[0], body: f[1] } : { contentType: "text/html; charset=utf-8", body: html });
});
await page.goto("http://preview/");
await page.waitForFunction(() => window.draw);
if (clear) await page.evaluate(() => { window.sharpness = 4; document.getElementById("stage").style.background = "none"; });
const findings = new Map(); // one line for each place, with its longest words
for (const shot of shots) {
  await page.setViewportSize({ width: shot.width, height: shot.height });
  for (const f of await page.evaluate(([s, c]) => window.draw(s, c), [shot, check])) {
    const key = [f.kind, f.path.replace(/\d+/g, ""), shot.name.replace(/\d+_\d+$|_\d+$/, "")].join("|"), old = findings.get(key);
    if (!old) findings.set(key, { ...f, at: [shot.name] });
    else { old.at.push(shot.name); if (f.text.length > old.text.length) Object.assign(old, f); }
  }
  if (!check) await page.screenshot({ path: join(outDir, shot.name + ".png"), omitBackground: clear });
}
for (const f of [...findings.values()].sort((a, b) => a.kind.localeCompare(b.kind) || a.path.localeCompare(b.path)))
  console.log(`${f.kind} (${f.much}) ${f.text} ${f.path} in ${f.at[0]}${f.at.length > 1 ? ` and ${f.at.length - 1} more` : ""}`);
console.log(`${shots.length} shots, ${findings.size} findings`);
await browser.close();
