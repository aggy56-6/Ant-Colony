// node tools/preview/drafts/render.mjs <draft.mjs> <outDir> [name filter] [--2x]
// A draft exports `shots`: { name: () => svg(w, h, body, backdrop?) }. Backdrop: .out/backdrop.png (render.mjs --single of the yard).
// Models: .out/models/<building|queen>_<id>.png, cut out of the fine sheets of docs/PICTURES.md, "Making them again".
import { mkdirSync, readFileSync, existsSync } from "node:fs"; import { createRequire } from "node:module"; import { resolve, join, dirname } from "node:path"; import { fileURLToPath, pathToFileURL } from "node:url";
const here = dirname(fileURLToPath(import.meta.url)), top = join(here, "../../.."), require = createRequire(import.meta.url);
let chromium; for (const p of ["playwright", "/opt/node22/lib/node_modules/playwright"]) try { ({ chromium } = require(p)); break; } catch {}
const args = process.argv.slice(2).filter(a => !a.startsWith("--")), [file, out, filter = ""] = args, k = process.argv.includes("--2x") ? 2 : 1;
const { shots } = await import(pathToFileURL(resolve(file))); mkdirSync(out, { recursive: true });
const browser = await chromium.launch(), page = await browser.newPage({ deviceScaleFactor: k });
const F = { "Denk One": "denk-one-latin-400-normal", "Oswald": "oswald-latin-700-normal", "Sarpanch": "sarpanch-latin-800-normal", "Roboto Condensed": "roboto-condensed-latin-800-normal" };
await page.route("http://d/**", r => { const u = decodeURIComponent(new URL(r.request().url()).pathname); if (u === "/") return r.fulfill({ contentType: "text/html", body: "<!doctype html><style>" + Object.keys(F).map(f => `@font-face{font-family:"${f}";src:url("/f/${f}.woff2")}`).join("") + "body{margin:0}svg{display:block}</style><body>" });
  if (u.startsWith("/f/")) { const f = u.slice(3, -6); return r.fulfill({ contentType: "font/woff2", body: readFileSync(join(here, "../node_modules/@fontsource", f.toLowerCase().replace(/ /g, "-"), "files", F[f] + ".woff2")) }); }
  if (u.startsWith("/m/")) return r.fulfill({ contentType: "image/png", body: readFileSync(join(top, ".out/models", u.slice(3))) });
  const b = join(top, ".out/backdrop.png"); return existsSync(b) ? r.fulfill({ contentType: "image/png", body: readFileSync(b) }) : r.abort(); });
await page.goto("http://d/");
for (const [name, make] of Object.entries(shots)) { if (!name.includes(filter)) continue; const s = make(); await page.setViewportSize({ width: s.w, height: s.h });
  await page.evaluate(async h => { document.body.innerHTML = h; for (const f of ["Denk One", "Oswald", "Sarpanch", "Roboto Condensed"]) await document.fonts.load(`20px "${f}"`); await Promise.all([...document.querySelectorAll("image")].map(i => { const m = new Image(); m.src = i.getAttribute("href"); return m.decode().catch(() => {}); })); }, s.svg);
  await page.screenshot({ path: join(out, name + ".png") }); console.log(join(out, name + ".png")); }
await browser.close();
