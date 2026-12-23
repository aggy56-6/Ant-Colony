// node tools/preview/ui/glyphs.mjs   Measures the two fonts of the game and writes src/client/UI/Glyphs.luau.
import { readFileSync, writeFileSync } from "node:fs";
import { createRequire } from "node:module";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
const here = dirname(fileURLToPath(import.meta.url)), modules = join(here, "../node_modules");
const require = createRequire(import.meta.url);
let chromium;
for (const p of ["playwright", "/opt/node22/lib/node_modules/playwright"]) try { ({ chromium } = require(p)); break; } catch {}
const font = f => readFileSync(join(modules, f)).toString("base64");
const fonts = {
  display: font("@fontsource/fredoka-one/files/fredoka-one-latin-400-normal.woff2"),
  body: font("@fontsource/nunito/files/nunito-latin-800-normal.woff2"),
};
const browser = await chromium.launch(), page = await browser.newPage();
const widths = await page.evaluate(async fonts => {
  const out = {}, ctx = document.createElement("canvas").getContext("2d");
  for (const [name, data] of Object.entries(fonts)) {
    document.fonts.add(await new FontFace(name, `url(data:font/woff2;base64,${data})`).load());
    ctx.font = `1000px ${name}`;
    const m = ctx.measureText("Ag"), line = m.fontBoundingBoxAscent + m.fontBoundingBoxDescent; // Roblox's TextSize
    out[name] = Array.from({ length: 95 }, (_, i) => Math.round(ctx.measureText(String.fromCharCode(32 + i)).width / line * 1000));
  }
  return out;
}, fonts);
await browser.close();
const rows = list => { let s = ""; for (let i = 0; i < 95; i += 16) s += `\t\t${list.slice(i, i + 16).join(", ")},\n`; return s; };
writeFileSync(join(here, "../../../src/client/UI/Glyphs.luau"), `--!strict
-- Made by tools/preview/ui/glyphs.mjs: how wide the letters from space to ~ are, in thousandths of the text size.
return {
	-- stylua: ignore
	display = {
${rows(widths.display)}\t},
	-- stylua: ignore
	body = {
${rows(widths.body)}\t},
}
`);
