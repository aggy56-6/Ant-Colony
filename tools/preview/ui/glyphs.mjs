// node tools/preview/ui/glyphs.mjs   Measures the font of the game and writes src/client/UI/Glyphs.luau.
import { readFileSync, writeFileSync } from "node:fs";
import { createRequire } from "node:module";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
const here = dirname(fileURLToPath(import.meta.url)), modules = join(here, "../node_modules");
const require = createRequire(import.meta.url);
let chromium;
for (const p of ["playwright", "/opt/node22/lib/node_modules/playwright"]) try { ({ chromium } = require(p)); break; } catch {}
const font = f => readFileSync(join(modules, f)).toString("base64");
const data = font("@fontsource/denk-one/files/denk-one-latin-400-normal.woff2");
const browser = await chromium.launch(), page = await browser.newPage();
const widths = await page.evaluate(async data => {
  document.fonts.add(await new FontFace("Denk", `url(data:font/woff2;base64,${data})`).load());
  const ctx = document.createElement("canvas").getContext("2d"); ctx.font = "1000px Denk";
  const m = ctx.measureText("Ag"), line = m.fontBoundingBoxAscent + m.fontBoundingBoxDescent; // Roblox's TextSize
  return Array.from({ length: 95 }, (_, i) => Math.round(ctx.measureText(String.fromCharCode(32 + i)).width / line * 1000));
}, data);
await browser.close();
const rows = list => { let s = ""; for (let i = 0; i < 95; i += 16) s += `\t${list.slice(i, i + 16).join(", ")},\n`; return s; };
writeFileSync(join(here, "../../../src/client/UI/Glyphs.luau"), `--!strict
-- Made by tools/preview/ui/glyphs.mjs: how wide the letters from space to ~ are, in thousandths of the text size.
-- stylua: ignore
return {
${rows(widths)}} :: { number }
`);
