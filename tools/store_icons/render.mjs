// node tools/store_icons/render.mjs <out folder> [names...]   Writes robux/*.png and badges/*.png, 512 x 512. First: npm i in this folder.
import { readFileSync, writeFileSync, mkdirSync } from "node:fs";
import { createRequire } from "node:module";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
const here = dirname(fileURLToPath(import.meta.url)), require = createRequire(import.meta.url);
let chromium;
for (const p of ["playwright", "/opt/node22/lib/node_modules/playwright"]) try { ({ chromium } = require(p)); break; } catch {}
const [out, ...only] = process.argv.slice(2);
const browser = await chromium.launch({ args: ["--use-gl=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"] });
const page = await browser.newPage();
page.on("pageerror", e => { console.error("page:", e.message); process.exit(1); });
page.on("console", m => m.type() === "error" && console.error(m.text()));
await page.route("http://icons/**", r => {
  const p = new URL(r.request().url()).pathname;
  if (p === "/") return r.fulfill({ contentType: "text/html", body: `<script type="importmap">{"imports":{"three":"/node_modules/three/build/three.module.js","three/addons/":"/node_modules/three/examples/jsm/"}}</script><script type="module" src="/page.js"></script>` });
  try { return r.fulfill({ contentType: "text/javascript", body: readFileSync(join(here, p)) }); } catch { return r.fulfill({ status: 404, body: "" }); }
});
await page.goto("http://icons/");
await page.waitForFunction(() => window.names);
for (const [name, set] of await page.evaluate(() => window.names)) {
  if (only.length && !only.includes(name)) continue;
  mkdirSync(join(out, set), { recursive: true });
  writeFileSync(join(out, set, name + ".png"), Buffer.from((await page.evaluate(n => window.draw(n), name)).split(",")[1], "base64"));
  console.log(set + "/" + name + ".png");
}
await browser.close();
