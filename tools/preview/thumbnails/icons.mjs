// ROUND=2 node icons.mjs [other icon.png...]   Square icons from the renders in .out/thumbs -> docs/icons/round-<ROUND>/, plus overview.png, where the others stand first.
//   all.sh 32 1 real && ROUND=3 node icons.mjs <round 2's i2-4-strong-ant.png>   the same picture with the ant as it is in the game
//   all.sh 32 1 haul column giant && ROUND=2 node icons.mjs
//   all.sh 32 1 facepoor facerich lunch burst && ROUND=1 node icons.mjs <current.png>
// Flat rays, hard edges and one light rim around every subject: no blur and no letters, so that they hold at 64 px.
import { existsSync, mkdirSync, readFileSync } from "node:fs";
import { createRequire } from "node:module";
import { basename, dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { C, close, light, poly, reseed, ridge } from "../drafts/kit.mjs";
const round = process.env.ROUND ?? "2", here = dirname(fileURLToPath(import.meta.url)), root = join(here, "../../.."), require = createRequire(import.meta.url), out = join(root, `docs/icons/round-${round}`);
let chromium;
for (const p of ["playwright", "/opt/node22/lib/node_modules/playwright"]) try { ({ chromium } = require(p)); break; } catch {}
const uri = f => `data:image/png;base64,${readFileSync(f).toString("base64")}`, INK = "#160d12";
const svg = s => `<svg viewBox="0 0 1024 1024">${s}</svg>`, bg = css => `<div style="background:${css}"></div>`, clip = (p, s) => `<div style="clip-path:polygon(${p})">${s}</div>`;
// a cut-out with a hard rim: grown by a square, so its corners stay corners
const rim = (id, color, r) => `<filter id="${id}" x="-10%" y="-10%" width="120%" height="120%" color-interpolation-filters="sRGB"><feMorphology in="SourceAlpha" operator="dilate" radius="${r}"/><feComponentTransfer result="m"><feFuncA type="linear" slope="3"/></feComponentTransfer><feFlood flood-color="${color}"/><feComposite in2="m" operator="in"/><feMerge><feMergeNode/><feMergeNode in="SourceGraphic"/></feMerge></filter>`;
const pic = (names, id, move = "") => `<g filter="url(#${id})"><g transform="${move}">${names.map(n => `<image href="${uri(join(root, `.out/thumbs/${n}.png`))}" width="1024" height="1024"/>`).join("")}</g></g>`;
const rays = (cx, cy, color, n, turn = 0) => Array.from({ length: n }, (_, i) => { const p = q => `${cx + Math.cos(q) * 1500},${cy + Math.sin(q) * 1500}`, a = i / n * 2 * Math.PI + turn; return `<polygon points="${cx},${cy} ${p(a)} ${p(a + Math.PI / n)}" fill="${color}"/>`; }).join("");
const shape = (pts, fill, w = 18) => `<polygon points="${pts}" fill="${fill}" stroke="${INK}" stroke-width="${w * 2}" stroke-linejoin="miter" paint-order="stroke"/>`;

const TOP = 556, FOOT = 468; // the slanted cut of the split face
// round 2: the banded light and the cut earth of the loading screen
const MOON = ["#0d4a4a", "#0f6460", "#138078", "#1fa08e", "#48c4a2", "#9fe8bc", "#fbf3c0"], DAY = ["#0b57c4", "#1273dc", "#1e90f2", "#45aefa", "#86d0ff", "#c9ecff", "#fff6d8"];
const sun = (x, y, r, bands, grow) => svg(light(0, 0, 1024, 1024, x, y, r, bands, grow));
const earth = (y, seed, back = C.rim) => { reseed(seed); return poly(close(ridge(-20, 1064, y, { steps: 6, rough: 16 }), 1100), back) + poly(close(ridge(-20, 1064, y + 34, { steps: 7, rough: 10 }), 1100), C.ink); };
const tunnel = seed => { reseed(seed); const n = 15, ring = (r, k) => Array.from({ length: n }, (_, i) => { const a = i / n * 2 * Math.PI, w = r * (1 + (((i * 7 + seed) % 5) - 2) * k); return `${(512 + Math.cos(a) * w).toFixed()},${(500 + Math.sin(a) * w).toFixed()}`; }).join(" "); return `<path fill-rule="evenodd" fill="${C.rim}" d="M-9,-9H1033V1033H-9Z M${ring(500, .022)}Z"/><path fill-rule="evenodd" fill="${C.ink}" d="M-9,-9H1033V1033H-9Z M${ring(548, .022)}Z"/>`; };
// a cut Amber like the one on the wallet, k times 100 px wide
const gem = (x, y, k, turn, line = INK, w = 9) => { const p = (pts, c) => `<polygon points="${pts}" fill="${c}"/>`, all = "-52,-46 -26,-66 28,-66 54,-44 60,-6 4,66 -8,66 -60,-8"; return `<g transform="translate(${x} ${y}) rotate(${turn}) scale(${k * 1.32} ${k})">` + `<polygon points="${all}" fill="${line}" stroke="${line}" stroke-width="${w}" stroke-linejoin="miter"/>`
  + p(all, "#f58a0c") + p("-52,-46 -26,-66 -30,-14 -60,-8", "#ffbe2e") + p("-26,-66 28,-66 26,-16 -30,-14", "#ffe066") + p("28,-66 54,-44 60,-6 26,-16", "#ffab1c") + p("-60,-8 -30,-14 -8,66", "#ff9a12") + p("-30,-14 26,-16 4,66 -8,66", "#ffb526") + p("26,-16 60,-6 4,66", "#d9640a") + p("-18,-58 6,-58 2,-24 -20,-23", "#fff3b8") + "</g>"; };
const spark = (x, y, r) => `<polygon points="${[[0, -1], [.2, -.2], [1, 0], [.2, .2], [0, 1], [-.2, .2], [-1, 0], [-.2, -.2]].map(([a, b]) => `${x + a * r},${y + b * r}`).join(" ")}" fill="#fff"/>`;
const pages = {
  "i1-1-rags-to-riches": () => svg(`<defs>${rim("cold", "#e6f0ff", 9)}${rim("warm", "#fff3b0", 9)}</defs>`)
    + clip(`0 0,${TOP}px 0,${FOOT}px 1024px,0 1024px`, bg("#5f7897") + svg(Array.from({ length: 20 }, (_, i) => { const x = 40 + i % 4 * 140 + (i >> 2) % 2 * 70, y = (i >> 2) * 210 - 40; return `<polygon points="${x},${y} ${x + 20},${y} ${x - 6},${y + 110} ${x - 26},${y + 110}" fill="#7d9abb"/>`; }).join("")
      + pic(["facepoor.hero"], "cold", "translate(-8 16)")
      // one big tear, cut like everything else
      + `<g transform="translate(-26 -40)">` + shape("262,700 298,700 298,744 324,744 324,788 350,788 350,872 324,872 324,898 236,898 236,872 210,872 210,788 236,788 236,744 262,744", "#27bdff", 15) + `<polygon points="236,800 262,800 262,848 236,848" fill="#fff"/></g>`))
    + clip(`${TOP}px 0,1024px 0,1024px 1024px,${FOOT}px 1024px`, bg("#e8182c") + svg(rays(512, 520, "#ff5a1f", 14, .1) + pic(["facerich.hero"], "warm")))
    + svg(`<path d="M${TOP + 4},-40 L${FOOT - 4},1064" stroke="${INK}" stroke-width="40"/><path d="M${TOP + 4},-40 L${FOOT - 4},1064" stroke="#fff" stroke-width="16"/>`),
  "i1-2-big-lunch": () => bg("#1590f5") + svg(`<defs>${rim("w", "#ffffff", 9)}</defs>` + rays(512, 560, "#46b4ff", 14, .1) + pic(["lunch.hero", "lunch.food"], "w")),
  "i1-3-out-of-the-hill": () => bg("#06b89a") + svg(`<defs>${rim("w", "#fff6cc", 9)}</defs>` + rays(512, 470, "#3fe0b4", 14, .1) + pic(["burst.mound"], "w") + pic(["burst.clods"], "w") + pic(["burst.hero"], "w")),
  "i2-4-strong-ant": () => sun(512, 400, 250, MOON, .34) + svg(`<defs>${rim("w", "#fff6cc", 9)}</defs>` + earth(850, 5) + `<g filter="url(#w)">${gem(560, 272, 3.5, 5)}</g>` + pic(["haul.hero"], "w") + spark(330, 150, 70) + spark(806, 262, 42)),
  "i3-4-strong-ant": () => sun(512, 400, 250, MOON, .34) + svg(`<defs>${rim("w", "#fff6cc", 6)}</defs>` + earth(850, 5) + `<g filter="url(#w)">${gem(575, 226, 2.8, 5, "#8a3f10", 5)}</g>` + pic(["real.hero"], "w") + spark(392, 132, 64) + spark(776, 218, 40)),
  "i2-5-ant-army": () => sun(512, 430, 210, C.glow, .34) + svg(`<defs>${rim("w", "#fff6cc", 9)}<filter id="shade" color-interpolation-filters="sRGB"><feColorMatrix values=".78 0 0 0 0  0 .68 0 0 0  0 0 .6 0 0  0 0 0 1 0"/></filter></defs>` + tunnel(3) + earth(880, 9) + pic(["column.army"], "shade") + pic(["column.hero"], "w")),
  "i2-6-tiny-and-huge": () => sun(560, 400, 260, DAY, .34) + svg(`<defs>${rim("w", "#fff6cc", 9)}</defs>` + earth(735, 12) + pic(["giant.giant"], "w") + pic(["giant.tiny"], "w")),
};
mkdirSync(out, { recursive: true });
const browser = await chromium.launch(), page = await browser.newPage();
const css = "*{margin:0;box-sizing:border-box}body{background:#17181c;font:600 22px sans-serif;color:#ccc}#p{position:relative;overflow:hidden;width:1024px;height:1024px}#p div,#p svg{position:absolute;left:0;top:0;width:1024px;height:1024px}";
const snap = async (w, h, body, file) => { await page.setViewportSize({ width: w, height: h }); await page.setContent(`<style>${css}</style>${body}`); await page.screenshot({ path: file }); };
const mine = Object.entries(pages).filter(([n]) => n.startsWith(`i${round}-`));
for (const [n, f] of mine) await snap(1024, 1024, `<div id="p">${f()}</div>`, join(out, n + ".png"));
// the current icon and the new ones: large, and at 150 and 64 px on dark and on light
const all = [...process.argv.slice(2).filter(existsSync).map(f => [basename(f, ".png").replace(/^i\d-/, "").replace("-", ". ").replace(/-/g, " "), uri(f)]), ...mine.map(([n]) => [n.slice(3).replace("-", ". ").replace(/-/g, " "), uri(join(out, n + ".png"))])];
const im = (s, w) => `<img src="${s}" style="width:${w}px;height:${w}px;border-radius:${w * .14}px;display:block">`, small = (s, c) => `<div style="background:${c};padding:18px;display:flex;gap:20px;align-items:flex-end">${im(s, 150)}${im(s, 64)}</div>`;
await snap(all.length * 480 + 30, 960, `<div style="display:flex;gap:30px;padding:30px">${all.map(([n, s]) => `<div style="width:450px"><p style="margin-bottom:12px">${n}</p>${im(s, 450)}<div style="height:22px"></div>${small(s, "#101114")}${small(s, "#f4f5f7")}</div>`).join("")}</div>`, join(out, "overview.png"));
await browser.close();
