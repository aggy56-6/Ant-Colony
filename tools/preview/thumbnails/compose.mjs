// ROUND=3 node compose.mjs [name...]   Text, rays, arrows and glow over the renders in .out/thumbs -> docs/thumbnails/round-<ROUND>/*.png, plus contact.png.
const round = process.env.ROUND ?? "3";
import { readFileSync, existsSync, mkdirSync } from "node:fs";
import { createRequire } from "node:module";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
const here = dirname(fileURLToPath(import.meta.url)), root = join(here, "../../.."), require = createRequire(import.meta.url), out = join(root, `docs/thumbnails/round-${round}`);
let chromium;
for (const p of ["playwright", "/opt/node22/lib/node_modules/playwright"]) try { ({ chromium } = require(p)); break; } catch {}
const uri = f => `data:image/png;base64,${readFileSync(f).toString("base64")}`, img = n => uri(join(root, `.out/thumbs/${n}.png`));
const font = readFileSync(join(here, "../node_modules/@fontsource/fredoka-one/files/fredoka-one-latin-400-normal.woff2")).toString("base64");
let ids = 0;
// Thick outlined type with a dark extruded underside. fill: [top, bottom]
const text = (x, y, size, str, fill, { rot = 0, anchor = "middle", ink = "#140a10", stroke = .2, depth = .07, edge = "", plug = [] } = {}) => { const id = "g" + ids++;
  const t = (dy, w, c, f) => `<text x="${x}" y="${y + dy}" text-anchor="${anchor}" font-size="${size}" fill="${f}" stroke="${c}" stroke-width="${w}" stroke-linejoin="round" paint-order="stroke">${str}</text>`;
  return `<g transform="rotate(${rot} ${x} ${y})"><defs><linearGradient id="${id}" x1="0" y1="0" x2="0" y2="1"><stop offset=".2" stop-color="${fill[0]}"/><stop offset=".85" stop-color="${fill[1]}"/></linearGradient></defs>
  ${edge ? t(size * depth * .5, size * (stroke + .13), edge, edge) : ""}<g transform="rotate(${-rot} ${x} ${y})">${plug.map(p => `<circle cx="${p[0]}" cy="${p[1]}" r="${p[2]}" fill="${ink}"/>`).join("")}</g>${t(size * depth, size * stroke, ink, ink)}${t(0, size * stroke, ink, ink)}${t(0, 0, "none", `url(#${id})`)}</g>`; };
const rays = (cx, cy, color, n = 18, op = .35, len = 1900) => `<g opacity="${op}">${Array.from({ length: n }, (_, i) => { const a = i / n * 6.283 + .09, b = a + 3.14 / n; const p = q => `${cx + Math.cos(q) * len},${cy + Math.sin(q) * len}`; return `<polygon points="${cx},${cy} ${p(a)} ${p(b)}" fill="${color}"/>`; }).join("")}</g>`;
const arrow = (d, head, rot, c = "#ff2f2f", w = 34) => `<g stroke-linecap="round" stroke-linejoin="round"><path d="${d}" fill="none" stroke="#140a10" stroke-width="${w + 26}"/><g transform="translate(${head}) rotate(${rot}) scale(${w / 34})"><polygon points="0,-62 88,0 0,62" fill="${c}" stroke="#140a10" stroke-width="26" paint-order="stroke"/></g><path d="${d}" fill="none" stroke="${c}" stroke-width="${w}"/><g transform="translate(${head}) rotate(${rot}) scale(${w / 34})"><polygon points="0,-62 88,0 0,62" fill="${c}"/></g></g>`;
const svg = s => `<svg>${s}</svg>`, pic = (n, css = "") => `<img src="${img(n)}" style="${css}">`;
const glow = (x, y, r, c) => `<div style="background:radial-gradient(circle ${r}px at ${x}px ${y}px, ${c}, transparent)"></div>`;
const vig = `<div style="background:radial-gradient(ellipse at 50% 48%, transparent 62%, #0006)"></div>`;
const WHITE = ["#ffffff", "#e8f4ff"], GOLD = ["#fff27a", "#ffae00"], GREEN = ["#c8ff6a", "#35d421"], RED = ["#ff7a4a", "#f0101c"];
const halo = (c, r) => `filter:drop-shadow(0 0 ${r}px ${c}) drop-shadow(0 0 ${r / 2}px ${c})`;

// The rays go over the sky only: the render is laid on top again from the horizon down.
const sky = (n, x, y, color, count, op, from, to) => pic(n) + `<div>${svg(rays(x, y, color, count, op))}</div><div style="-webkit-mask-image:linear-gradient(transparent ${from}%,#000 ${to}%)">${pic(n)}</div>`;
// light through the shell: a jagged crack across the egg, with two branches
const SPLIT = "M1078,520 L1108,512 L1155,448 L1200,535 L1265,425 L1330,530 L1398,442 L1450,528 L1512,470 M1265,425 L1232,345 L1285,268 M1330,530 L1362,622 L1322,700";
const CRACK = `<g fill="none" stroke-linejoin="miter" stroke-linecap="square"><path d="${SPLIT}" stroke="#e08a00" stroke-width="36"/><path d="${SPLIT}" stroke="#fffbd8" stroke-width="17"/></g>`;
const HALF = "M762,-20 L602,1100";
const all = {
  "r3-1-egg": [1920, 1080, () => sky("treasure", 1290, 480, "#ffe98a", 20, .42, 60, 74) + glow(1290, 520, 700, "#ffd84acc") + pic("treasure.egg", halo("#ffe45c", 30)) + `<div style="filter:drop-shadow(0 0 26px #ffd21a) drop-shadow(0 0 60px #ffb000)">${svg(CRACK)}</div>` + pic("treasure.hero", halo("#ffffff", 12)) + vig],
  "r3-2-run": [1920, 1080, () => sky("chase", 1240, 330, "#ffb04a", 18, .26, 58, 72) + glow(1240, 360, 700, "#ff6a2acc") + pic("chase.boss", halo("#ffa03a", 20)) + pic("chase.hero", halo("#ffffff", 12))
      + svg(text(470, 330, 300, "RUN!", RED, { rot: -5, edge: "#ffe13a", stroke: .24 })) + vig],
  "r3-3-mine": [1920, 1080, () => sky("steal", 1300, 420, "#ffffff", 20, .34, 52, 66) + glow(1320, 420, 620, "#fff6c0bb") + pic("steal.prize", halo("#fff2a0", 22)) + pic("steal.army") + pic("steal.hero", halo("#ffffff", 12))
      + svg(text(470, 285, 250, "MINE!", GOLD, { rot: -5, edge: "#e0202a", stroke: .24 })) + vig],
  "r3-4-poor-to-rich": [1920, 1080, () => sky("rich", 1290, 480, "#ffffff", 20, .4, 60, 74) + glow(1290, 480, 640, "#fffbd0cc") + pic("rich.hill") + pic("rich.hero", halo("#ffffff", 14))
      + `<div style="clip-path:polygon(0 0,760px 0,600px 1080px,0 1080px)">${pic("start")}<div style="background:linear-gradient(#27456099,#27456033 60%)"></div>${pic("start.hero", halo("#ffffff", 7))}</div>`
      + svg(`<path d="${HALF}" stroke="#140a10" stroke-width="42"/><path d="${HALF}" stroke="#fff" stroke-width="24"/>` + text(330, 260, 270, "+1", WHITE) + text(1640, 270, 225, "+1B", GREEN)) + vig],
  "r2-1-tiny-to-golden": [1920, 1080, () => {
    const left = "clip-path:polygon(0 0,760px 0,600px 1080px,0 1080px)";
    return sky("empire", 1370, 480, "#fff6b0", 20, .4, 46, 62) + glow(1370, 560, 460, "#fff2a0bb") + pic("empire.back") + pic("empire.royal", halo("#ffe45c", 24)) + pic("empire.army") + pic("empire.hero", halo("#ffffff", 10))
      + `<div style="${left}">${pic("start")}<div style="background:linear-gradient(#27456099,#27456033 60%)"></div>${pic("start.hero", halo("#ffffff", 7))}</div>`
      + svg(`<path d="M762,-20 L602,1100" stroke="#140a10" stroke-width="42"/><path d="M762,-20 L602,1100" stroke="#fff" stroke-width="24"/>`
        + text(345, 225, 225, "+2/s", WHITE) + text(1330, 225, 225, "+4.16B/s", GREEN) + arrow("M440,440 Q570,310 720,370", "720,370", 32, "#ff2f2f", 38)) + vig; }],
  "r2-2-tiny-vs-boss": [1920, 1080, () => sky("boss", 1300, 300, "#ffb04a", 18, .24, 58, 72) + glow(1300, 330, 640, "#ff6a2acc") + pic("boss.boss", halo("#ffa03a", 18)) + pic("boss.army") + pic("boss.hero", halo("#ffffff", 12))
      + svg(text(395, 265, 262, "BOSS", RED, { rot: -4, edge: "#ffd23a", stroke: .25, plug: [[321, 185, 34]] }) + arrow("M760,205 Q850,120 1010,140", "1010,140", 12, "#ffd23a") + text(560, 500, 170, "YOU", WHITE, { rot: 4 }) + arrow("M660,530 Q725,545 748,585", "748,585", 76, "#ffffff", 28)) + vig],
  "r2-3-one-vs-hundred": [1920, 1080, () => sky("versus", 760, 640, "#ffffff", 22, .3, 58, 70) + glow(620, 640, 560, "#fff2a0cc") + pic("versus.army") + pic("versus.hero", halo("#ffe45c", 18)) + pic("versus.flung", halo("#ffffff", 7))
      + svg(text(330, 330, 330, "1", GOLD, { edge: "#e0202a" }) + text(720, 290, 180, "VS", WHITE, { rot: -5 }) + text(1290, 300, 300, "100", ["#8fe0ff", "#1f7dff"])) + vig],
  "r2-4-common-to-titan": [1920, 1080, () => sky("rarity", 1500, 330, "#ffffff", 20, .3, 52, 66) + glow(1500, 340, 560, "#c8fff0dd") + pic("rarity.titan", halo("#eafff8", 16)) + pic("rarity.steps") + pic("rarity.cast", halo("#ffffff", 5))
      + svg(text(425, 625, 156, "COMMON", ["#ffffff", "#b8c6d0"], { rot: -4 }) + arrow("M800,560 Q960,540 1080,440", "1080,440", -38, "#ffd23a", 32) + text(740, 310, 280, "TITAN", ["#b8fff0", "#10c8a8"], { rot: -4, edge: "#ffffff", stroke: .24 })) + vig],
  "r2-icon-1-happy-worker": [512, 512, () => `<div style="background:radial-gradient(circle at 50% 55%,#bff2ff,#27a4ff 48%,#0a5fe8)"></div>` + svg(rays(256, 280, "#ffffff", 16, .28, 600)) + pic("iconjoy.hero", halo("#ffffff", 5))],
  "r2-icon-2-angry-boss": [512, 512, () => `<div style="background:radial-gradient(circle at 50% 50%,#fff0a8,#ff4f9a 48%,#5a0a9a)"></div>` + svg(rays(256, 230, "#ffe08a", 16, .4, 600)) + pic("iconrage.hero", halo("#fff0b0", 5))],
};
const pages = Object.fromEntries(Object.entries(all).filter(([n]) => n.startsWith(`r${round}-`)));
const css = `@font-face{font-family:F;src:url(data:font/woff2;base64,${font})}*{margin:0;box-sizing:border-box}body{background:#121215;font-family:F;overflow:hidden}#p{position:relative;overflow:hidden}#p>*,#p div,#p img,#p svg{position:absolute;inset:0;width:100%;height:100%}`;
mkdirSync(out, { recursive: true });
const only = process.argv.slice(2), browser = await chromium.launch();
const snap = async (w, h, body, file) => { const page = await browser.newPage({ viewport: { width: w, height: h } }); await page.setContent(`<style>${css}</style>${body}`); await page.evaluate(() => document.fonts.ready); await page.screenshot({ path: file }); await page.close(); };
for (const [n, [w, h, f]] of Object.entries(pages)) if (!only.length || only.some(o => n.includes(o))) await snap(w, h, `<div id="p" style="width:${w}px;height:${h}px">${f()}</div>`, join(out, n + ".png"));
const have = Object.entries(pages).filter(([n]) => existsSync(join(out, n + ".png"))), src = Object.fromEntries(have.map(([n]) => [n, uri(join(out, n + ".png"))]));
const wide = have.filter(([, p]) => p[0] > 512), icons = have.filter(([, p]) => p[0] === 512);
const im = (n, w, r = 8) => `<img src="${src[n]}" style="width:${w}px;border-radius:${r}px;display:block">`, row = s => `<div style="display:flex;gap:20px;align-items:flex-end;margin-bottom:24px">${s}</div>`, cap = s => `<div style="color:#bbb;font-size:18px;margin-bottom:10px">${s}</div>`;
await snap(1500, 1250, `<div style="padding:30px;width:1500px;height:1250px"><div style="display:grid;grid-template-columns:710px 710px;gap:20px;margin-bottom:24px">${wide.map(([n]) => im(n, 710, 12)).join("")}</div>`
  + `<div style="display:flex;gap:40px"><div>${cap(icons.length ? "Icons" : "")}${row(icons.map(([n]) => im(n, 300, 14)).join(""))}</div><div>${cap("Front-page size: wide at 150 px")}${row(wide.map(([n]) => im(n, 150)).join(""))}${(icons.length ? cap("Icons at 150 px and 64 px") : "")}${row(icons.map(([n]) => im(n, 150)).join("") + icons.map(([n]) => im(n, 64)).join(""))}</div></div></div>`, join(out, "contact.png"));
await browser.close();
