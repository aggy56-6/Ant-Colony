// node compose.mjs [name...]   Text, rays, arrows and glow over the renders in .out/thumbs -> docs/thumbnails/*.png, plus contact.png.
import { readFileSync, existsSync, writeFileSync } from "node:fs";
import { createRequire } from "node:module";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
const here = dirname(fileURLToPath(import.meta.url)), root = join(here, "../../.."), require = createRequire(import.meta.url), out = join(root, "docs/thumbnails");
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

const pages = {
  "thumb-1-tiny-to-golden": [1920, 1080, () => {
    const cutL = "clip-path:polygon(0 0,760px 0,600px 1080px,0 1080px)";
    return pic("empire") + `<div>${svg(rays(1290, 480, "#fff6b0", 20, .4))}</div><div style="-webkit-mask-image:linear-gradient(transparent 32%,#000 50%)">${pic("empire")}</div>` + glow(1290, 520, 480, "#fff2a0bb") + pic("empire.royal", halo("#ffe45c", 26)) + pic("empire.army") + pic("empire.hero", halo("#ffffff", 10))
      + `<div style="${cutL}"><div style="transform:translateX(-525px) scale(1.12);transform-origin:865px 700px">${pic("start")}${pic("start.hero", halo("#ffffff", 7))}</div><div style="background:linear-gradient(#27456088,#27456022 60%)"></div></div>`
      + svg(`<path d="M762,-20 L602,1100" stroke="#140a10" stroke-width="42"/><path d="M762,-20 L602,1100" stroke="#fff" stroke-width="24"/>`
        + text(345, 215, 215, "+2/s", WHITE) + text(1330, 218, 218, "+4.16B/s", GREEN) + arrow("M520,470 Q660,330 800,430", "800,430", 40)) + vig; }],
  "thumb-2-tiny-vs-boss": [1920, 1080, () => pic("boss") + `<div>${svg(rays(1200, 260, "#ffb04a", 18, .2))}</div>` + glow(1200, 330, 620, "#ff6a2acc") + `<div style="-webkit-mask-image:linear-gradient(transparent 60%,#000 72%)">${pic("boss")}</div>` + pic("boss.boss", halo("#ff8a2a", 16)) + pic("boss.army") + pic("boss.hero", halo("#ffffff", 12))
      + svg(text(395, 265, 262, "BOSS", RED, { rot: -4, edge: "#ffd23a", stroke: .25, plug: [[321, 185, 34]] }) + arrow("M750,235 Q800,195 850,212", "850,212", 22, "#ffd23a") + text(560, 560, 170, "YOU", WHITE, { rot: 4 }) + arrow("M610,610 Q650,660 655,720", "655,720", 88, "#ffffff", 28)) + vig],
  "thumb-3-raid-the-picnic": [1920, 1080, () => pic("picnic") + `<div style="clip-path:inset(0 0 58% 0)">${svg(rays(1330, 330, "#ffffff", 20, .28))}</div>` + `<div style="-webkit-mask-image:linear-gradient(transparent 30%,#000 44%)">${pic("picnic")}</div>` + pic("picnic.back") + pic("picnic.army") + pic("picnic.flag", halo("#ffffff", 9)) + pic("picnic.hero", halo("#ffffff", 7))
      + svg(text(500, 200, 160, "RAID THE", WHITE, { rot: -3 }) + text(500, 400, 218, "PICNIC!", GOLD, { rot: -3, edge: "#e0202a", plug: [[398, 333, 36], [758, 314, 36]] })) + vig],
  "thumb-4-one-crumb": [1920, 1080, () => pic("cookie") + `<div style="-webkit-mask-image:linear-gradient(#000 70%,transparent 82%)">${svg(rays(740, 420, "#ffffff", 22, .3))}</div>` + glow(740, 420, 640, "#fff6c0ee") + `<div style="-webkit-mask-image:linear-gradient(transparent 72%,#000 82%)">${pic("cookie")}</div>` + pic("cookie.cookie", halo("#ffe66a", 30)) + pic("cookie.fans") + pic("cookie.hero", halo("#ffffff", 10))
      + svg(text(1500, 330, 330, "+1", GREEN, { rot: 5 }) + text(1500, 530, 190, "CRUMB", WHITE, { rot: 5 })) + vig],
  "icon-1-happy-worker": [512, 512, () => `<div style="background:radial-gradient(circle at 50% 55%,#bff2ff,#27a4ff 48%,#0a5fe8)"></div>` + svg(rays(256, 280, "#ffffff", 16, .28, 600)) + `<div style="transform:scale(1.3) translate(0,-8px)">${pic("iconjoy.hero", halo("#ffffff", 5))}</div>`],
  "icon-2-angry-soldier": [512, 512, () => `<div style="background:radial-gradient(circle at 50% 55%,#fff27a,#ffb400 45%,#ef4a00)"></div>` + svg(rays(256, 270, "#fff6b0", 16, .45, 600)) + `<div style="transform:scale(1.1) translate(0,4px)">${pic("iconrage.hero", halo("#fffbe0", 5))}</div>`],
};
const css = `@font-face{font-family:F;src:url(data:font/woff2;base64,${font})}*{margin:0;box-sizing:border-box}body{background:#121215;font-family:F;overflow:hidden}#p{position:relative;overflow:hidden}#p>*,#p div,#p img,#p svg{position:absolute;inset:0;width:100%;height:100%}`;
const only = process.argv.slice(2), browser = await chromium.launch();
const snap = async (w, h, body, file) => { const page = await browser.newPage({ viewport: { width: w, height: h } }); await page.setContent(`<style>${css}</style>${body}`); await page.evaluate(() => document.fonts.ready); await page.screenshot({ path: file }); await page.close(); };
for (const [n, [w, h, f]] of Object.entries(pages)) if (!only.length || only.some(o => n.includes(o))) await snap(w, h, `<div id="p" style="width:${w}px;height:${h}px">${f()}</div>`, join(out, n + ".png"));
const have = Object.entries(pages).filter(([n]) => existsSync(join(out, n + ".png"))), src = Object.fromEntries(have.map(([n]) => [n, uri(join(out, n + ".png"))]));
const wide = have.filter(([, p]) => p[0] > 512), icons = have.filter(([, p]) => p[0] === 512);
const im = (n, w, r = 8) => `<img src="${src[n]}" style="width:${w}px;border-radius:${r}px;display:block">`, row = s => `<div style="display:flex;gap:20px;align-items:flex-end;margin-bottom:24px">${s}</div>`, cap = s => `<div style="color:#bbb;font-size:18px;margin-bottom:10px">${s}</div>`;
await snap(1500, 1250, `<div style="padding:30px;width:1500px;height:1250px"><div style="display:grid;grid-template-columns:710px 710px;gap:20px;margin-bottom:24px">${wide.map(([n]) => im(n, 710, 12)).join("")}</div>`
  + `<div style="display:flex;gap:40px"><div>${cap("Icons")}${row(icons.map(([n]) => im(n, 300, 14)).join(""))}</div><div>${cap("Front-page size: wide at 150 px")}${row(wide.map(([n]) => im(n, 150)).join(""))}${cap("Icons at 150 px and 64 px")}${row(icons.map(([n]) => im(n, 150)).join("") + icons.map(([n]) => im(n, 64)).join(""))}</div></div></div>`, join(out, "contact.png"));
await browser.close();
