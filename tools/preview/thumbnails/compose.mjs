// ROUND=3 node compose.mjs [name...]   Text, rays, arrows and glow over the renders in .out/thumbs -> docs/thumbnails/round-<ROUND>/*.png, plus contact.png.
const round = process.env.ROUND ?? "3";
import { readFileSync, existsSync, mkdirSync } from "node:fs";
import { createRequire } from "node:module";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { gem, spark } from "./gem.mjs";
import { C, ant as shade, antFace, close, cutText, icon as flat, LEAF, light, line, poly, reseed, ridge, root as rootlet, slab, textW, rnd } from "../drafts/kit.mjs";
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
// one jagged bolt down on the army, thin where it lands
const bolts = `<div style="filter:drop-shadow(0 0 30px #5ae0ff) drop-shadow(0 0 70px #2aa0ff)">${svg(`<g fill="#ffffff" stroke="#5ae8ff" stroke-width="16" stroke-linejoin="miter"><polygon points="1380,300 1600,300 1500,520 1590,505 1450,880 1450,640 1350,665"/></g>`)}</div>`;
const HALF = "M762,-20 L602,1100";
// round 5
const bg = (css, clip = "") => `<div style="background:${css};${clip}"></div>`, clipped = (poly, html) => `<div style="clip-path:polygon(${poly})">${html}</div>`;
const rain = `<g stroke="#b8cce8" stroke-width="5" opacity=".45">${Array.from({ length: 70 }, (_, i) => { const x = 900 + i * 379 % 1080, y = i * 211 % 900; return `<line x1="${x}" y1="${y}" x2="${x - 16}" y2="${y + 62}"/>`; }).join("")}</g>`;
const code = (x0, x1) => `<g font-family="monospace" font-weight="bold" font-size="40" fill="#25ff4a">${Array.from({ length: 9 * 24 }, (_, i) => { const c = i % 9, r = i / 9 | 0; return `<text x="${x0 + (c + .3) * (x1 - x0) / 9}" y="${r * 46 + 20}" opacity="${(.12 + .6 * ((c * 7 + r * 5) % 11) / 11).toFixed(2)}">${(c * 13 + r * 7 + (r * c) % 5) % 2}</text>`; }).join("")}</g>`;
const bar = (x, w, label, size) => `<rect x="${x}" y="0" width="${w}" height="190" fill="#e8141c"/><rect x="${x}" y="178" width="${w}" height="14" fill="#140a10"/>` + text(x + w / 2, 142, size, label, ["#ffffff", "#ffffff"], { stroke: .16, depth: .05 });
const icon = (n, css, ray, op, glowing) => [1024, 1024, () => bg(css) + svg(rays(512, 560, ray, 16, op, 1200)) + pic(n + ".hero", halo(glowing, 12))];
// round 6: the loading screen's light, letters and dark shapes round the 3D models
const DAY = ["#0f6fd0", "#1f8be0", "#45a6ea", "#ffb84a", "#ffcf6e", "#ffe9b2"];
const sun = (x, y, r, bands = C.glow, grow) => svg(light(0, 0, 1920, 1080, x, y, r, bands, grow));
const cutting = (str, x, y, h, o = {}) => cutText(str, x, y, h, { lip: C.clay, lipH: h * .13, edge: C.ink, edgeW: h * .11, tilt: 4, align: "c", ...o });
const dark = (from, rough, slope = 0, color = C.ink) => poly(close(ridge(-20, 1960, from, { steps: 9, rough, slope }), 1100), color);
const slash = (d, w = 26) => `<path d="${d}" stroke="${C.ink}" stroke-width="${w}" fill="none"/>`;
// round 7: an arrow cut from the same board as the letters. pts: where it bends; it ends in the head
const cutArrow = (pts, w, fill = C.glow[5], lip = C.rust) => { const [a, b] = pts.slice(-2), k = Math.hypot(b[0] - a[0], b[1] - a[1]), u = [(b[0] - a[0]) / k, (b[1] - a[1]) / k], at = (f, s) => [b[0] + u[0] * f * w - u[1] * s * w, b[1] + u[1] * f * w + u[0] * s * w];
  const d = `M${pts.map(p => p.join()).join("L")}`, draw = (c, o) => `<path d="${d}" fill="none" stroke="${c}" stroke-width="${w + o}" stroke-linejoin="miter"/>` + poly([at(-.25, -1.25), at(1.5, .06), at(-.2, 1.2)], c, o ? `stroke="${c}" stroke-width="${o}" stroke-linejoin="miter" stroke-miterlimit="3"` : "");
  return `<g transform="translate(0 ${w * .1})">${draw(C.ink, w * .62)}</g><g transform="translate(0 ${w * .2})">${draw(lip, 0)}</g>${draw(fill, 0)}`; };
// the bar over a place that changes hands, in the look of the game's cards: how much of it is taken
const captureBar = (x, y, w, h, part, mine, foe) => { const flag = (fx, c, l) => line([[fx, y - 26], [fx, y + h + 22]], C.ink, 26) + line([[fx, y - 18], [fx, y + h + 14]], "#a9713f", 12) + poly([[fx + 6, y - 20], [fx + 74, y - 12], [fx + 62, y + 14], [fx + 76, y + 40], [fx + 6, y + 36]], c, `stroke="${C.ink}" stroke-width="14" paint-order="stroke"`) + poly([[fx + 6, y - 20], [fx + 24, y - 18], [fx + 24, y + 37], [fx + 6, y + 36]], l);
  return slab(x, y, w, h, { fill: C.ink, lip: C.glow[4], lipH: 12, edge: C.ink, edgeW: 9, cut: 12, wob: 3 }) + slab(x + 14, y + 13, (w - 28) * part, h - 26, { fill: mine, cut: 4, wob: 2 }) + slab(x + 14 + (w - 28) * part + 7, y + 13, (w - 28) * (1 - part) - 7, h - 26, { fill: foe, cut: 4, wob: 2 }) + flag(x - 92, mine, "#0f4fb8") + flag(x + w + 26, foe, "#a51414"); };
// a ragged edge of earth where the ground meets the sky
const horizon = (top, low, color = C.ink, back = C.rim) => (poly(close(ridge(-20, 1960, top, { steps: 12, rough: 20 }), low), back) + poly(ridge(-20, 1960, top + 30, { steps: 14, rough: 12 }).concat(ridge(-20, 1960, low, { steps: 16, rough: 7 }).reverse()), color));
const rate = (str, x, y, h, o) => { const all = textW(str + "S", h) - h * .18, w = textW(str, h) + h * .1; return cutting(str, x - all / 2, y, h, { ...o, align: "l" }) + cutting("S", x - all / 2 + w, y + h * .27, h * .73, { ...o, align: "l", lipH: h * .13, edgeW: h * .11 }); };
// where two blows meet: splinters of light flying up
const sparks = (x, y) => [[-52, 40, 120, 9], [-20, 60, 175, 12], [8, 50, 215, 13], [38, 60, 150, 10]].map(([a, from, to, w]) => { const t = a * Math.PI / 180, at = (f, q) => [x + Math.sin(t) * f + Math.cos(t) * q, y - Math.cos(t) * f + Math.sin(t) * q];
  return poly([at(from, -w * .3), at(to * .8, -w), at(to, 0), at(to * .8, w), at(from, w * .3)], C.light, `stroke="${C.ink}" stroke-width="13" paint-order="stroke" stroke-linejoin="miter"`); }).join("");
// the colony on its hill. hills: colour, height and roughness of each ridge behind it, the last one is the land it stands on
const SKY = ["#2f93dc", "#4ba5e4", "#6cb8eb", "#93cdf2", "#bce1f7", "#e6f5f6"];
const KEY = `<svg width="0" height="0"><filter id="key" color-interpolation-filters="sRGB"><feColorMatrix values="1 0 0 0 0 0 1 0 0 0 0 0 1 0 0 14 -14 0 0 -.4"/></filter></svg>`; // leaves the lawn out of a picture
const ridges = hills => hills.map(([c, top, rough]) => poly(close(ridge(-20, 1960, top, { steps: 11, rough }), 1100), c)).join("");
const grow = (behind, hills, ground) => { reseed(19); return behind + svg(ridges(hills)) + clipped("0 440px,1920px 440px,1920px 1080px,0 1080px", ground) + pic("city.back") + pic("city.royal", halo("#ffe9b2", 14)) + pic("city.army") + pic("city.hero", halo("#ffe9b2", 12))
  + svg(cutting("GROW YOUR", 1335, 665, 104) + cutting("COLONY!", 1335, 805, 178, { fill: "#ffc94a" })); };
// the scene k times as large, held at the bottom and x % from the left; render it at a scale of 1.2
const closer = (k, x, html) => `<div style="transform:scale(${k});transform-origin:${x}% 100%">${html}</div>`;
// round 9
const MOON = ["#0d4a4a", "#0f6460", "#138078", "#1fa08e", "#48c4a2", "#9fe8bc", "#fbf3c0"], DUSK = ["#3a1244", "#5e1a4e", "#8c2650", "#bd3a48", "#e8603c", "#ff9448", "#ffd27a"], FIRE = ["#a3201c", "#c43222", "#e04c2a", "#f57038", "#ff9a52", "#ffc888"], NIGHT = ["#150c38", "#21134f", "#321c6e", "#4a2a94", "#6a42bd", "#b79af0", "#f1e6ff"], ROSE = ["#9c2f86", "#bd4299", "#d860ae", "#ec86c4", "#f8b0d8", "#ffdcec"], EMBER = ["#2a0c14", "#4a1418", "#7a2018", "#b0381a", "#e0601e", "#ff9a30", "#ffe08a"];
const LINE = "#3a1710", THIN = h => ({ edge: LINE, edgeW: h * .065, lipH: h * .11 }), words = (str, x, y, h, o = {}) => cutting(str, x, y, h, { ...THIN(h), ...o }), RIM = "filter:drop-shadow(0 0 3px #fff6cc) drop-shadow(0 0 3px #fff6cc) drop-shadow(0 0 3px #fff6cc)", SOFT = "filter:saturate(.82) brightness(.97)";
const stars = n => Array.from({ length: n }, () => { const x = rnd(0, 1920), y = rnd(0, 800), r = rnd(2, 6); return poly([[x, y - r], [x + r, y], [x, y + r], [x - r, y]], "#f1e6ff"); }).join("");
const health = (x, y, w, h, part) => slab(x, y, w, h, { fill: LINE, edge: LINE, edgeW: 9, cut: 12, wob: 3 }) + slab(x + 12, y + 12, (w - 24) * part, h - 24, { fill: "#ff3b30", lip: "#a51414", lipH: 6, cut: 4, wob: 2 });
const all = {
  // round 9: the creatures as they are in the game, thinner and lighter strokes
  "r9-01-poor-to-rich": [1920, 1080, () => { reseed(29); return sun(1340, 420, 330, SKY) + svg(ridges([["#7fb8a0", 600, 26], ["#5f9f5a", 655, 18], ["#4c8f35", 700, 9]])) + clipped("0 715px,1920px 715px,1920px 1080px,0 1080px", pic("hivereal.ground", SOFT)) + pic("hivereal.back") + pic("hivereal.royal", halo("#ffe9b2", 12)) + pic("hivereal.army") + pic("hivereal.hero", RIM)
      + clipped("0 0,760px 0,600px 1080px,0 1080px", sun(350, 520, 210, C.moon, .5) + pic("poorreal.ground") + svg(horizon(520, 580, "#0c1313", "#263c38")) + pic("poorreal.hero", RIM)) + svg(slash("M762,-20 L602,1100", 20) + rate("+2/", 335, 75, 170, { ...THIN(170), fill: "#f6ecbe", lip: "#688770" }) + rate("+4.16B/", 1330, 62, 196, { ...THIN(196), fill: "#a6dc4c", lip: "#3f6d24" }) + cutArrow([[430, 420], [560, 340], [735, 372]], 44, "#f0512c", "#8c2412")); }],
  "r9-02-grow": [1920, 1080, () => { reseed(19); return sun(985, 370, 270, SKY) + svg(ridges([["#7fb8a0", 335, 26], ["#5f9f5a", 385, 20], ["#4c8f35", 425, 10]])) + clipped("0 440px,1920px 440px,1920px 1080px,0 1080px", pic("cityreal.ground", SOFT)) + pic("cityreal.back") + pic("cityreal.royal", halo("#ffe9b2", 10)) + pic("cityreal.army") + pic("cityreal.hero", RIM)
      + svg(words("GROW YOUR", 1335, 665, 104) + words("COLONY!", 1335, 805, 178, { fill: "#ffc94a" })); }],
  "r9-03-boss": [1920, 1080, () => { reseed(41); return sun(1290, 430, 330, DUSK) + svg(ridges([["#5a1c38", 780, 30], ["#3d1228", 830, 16]])) + pic("bossreal.ground", "filter:brightness(.8)") + pic("bossreal.boss", RIM) + pic("bossreal.hero", RIM)
      + svg(words("BOSS!", 480, 90, 230, { fill: "#ff5a36", lip: "#8c1a1a" }) + health(150, 395, 660, 62, .82)); }],
  "r9-04-who-wins": [1920, 1080, () => { reseed(13); return clipped("0 0,1030px 0,890px 1080px,0 1080px", sun(480, 560, 260, FIRE, .5)) + clipped("1030px 0,1920px 0,1920px 1080px,890px 1080px", sun(1440, 560, 260, SKY, .5)) + svg(slash("M1030,-20 L890,1100", 20)) + svg(dark(880, 14)) + pic("duelreal.left", RIM) + pic("duelreal.right", RIM)
      + svg(words("WHO WINS?", 960, 62, 205)); }],
  "r9-05-steal-it": [1920, 1080, () => { reseed(17); return sun(1240, 420, 330, SKY) + svg(ridges([["#7fb8a0", 560, 26], ["#5f9f5a", 620, 16]])) + pic("heistreal.ground", SOFT) + pic("heistreal.prize", RIM) + pic("heistreal.army") + pic("heistreal.hero", RIM)
      + svg(words("STEAL IT!", 565, 75, 168, { fill: "#ffc94a" })); }],
  "r9-06-amber-rain": [1920, 1080, () => { reseed(23); const back = [[135, 440, 1.1, -12], [400, 360, 1.3, 14], [670, 420, .9, -6], [1250, 420, .9, 10], [1510, 360, 1.3, -12], [1785, 440, 1.1, 12], [960, 375, 1.4, 4], [265, 560, .6, 20], [1655, 560, .6, -20], [800, 560, .55, -14], [1130, 560, .55, 14]], front = [[105, 760, 1.7, -14], [1815, 740, 1.8, 13]], drop = ([x, y, k, t], w) => gem(x, y, k, t, "#8a3f10", w);
      return sun(960, 480, 300, MOON, .34) + svg(back.map(b => drop(b, 7)).join("") + horizon(880, 1100)) + pic("rainreal.army", RIM) + pic("rainreal.hero", RIM) + svg(front.map(b => drop(b, 6)).join("") + spark(350, 315, 44) + spark(1560, 320, 40) + spark(1010, 320, 46) + words("AMBER RAIN", 960, 42, 180, { fill: "#ffc94a" })); }],
  "r9-07-night-market": [1920, 1080, () => { reseed(61); return sun(960, 560, 250, NIGHT, .42) + svg(stars(70) + ridges([["#1d1147", 850, 34], ["#0f0928", 925, 14]])) + pic("marketreal.hero", RIM) + pic("marketreal.left", RIM) + pic("marketreal.right", RIM)
      + svg(words("NIGHT MARKET", 960, 55, 175, { fill: "#d9b8ff", lip: "#6a35c4" })); }],
  "r9-08-titan": [1920, 1080, () => { reseed(43); return sun(1300, 400, 340) + svg(ridges([["#b5602f", 700, 26], ["#8f4426", 745, 16]])) + pic("titanreal.ground", "filter:hue-rotate(-62deg) saturate(.75) brightness(.95)") + pic("titanreal.titan", RIM) + pic("titanreal.army")
      + svg(words("TITAN", 520, 110, 260, { fill: "#4be8cb", lip: "#0d7768" })); }],
  "r9-09-which-queen": [1920, 1080, () => { reseed(5); const cols = [["one", "0 0,625px 0,665px 1080px,0 1080px", 320, FIRE], ["two", "625px 0,1295px 0,1255px 1080px,665px 1080px", 960, SKY], ["three", "1295px 0,1920px 0,1920px 1080px,1255px 1080px", 1600, ROSE]];
      return cols.map(([n, p, x, b]) => clipped(p, sun(x, 600, 210, b, .5) + svg(dark(985, 10)) + pic("queensreal." + n, RIM))).join("") + svg(slash("M625,-10 L665,1090", 20) + slash("M1295,-10 L1255,1090", 20) + words("WHICH QUEEN?", 960, 40, 148)); }],
  "r9-10-reborn": [1920, 1080, () => { reseed(71); return sun(960, 560, 300, EMBER, .4) + pic("phoenixreal.embers") + svg(ridges([["#4a1414", 900, 50], ["#1c0a0c", 960, 24]])) + pic("phoenixreal.hero", RIM)
      + svg(words("REBORN", 960, 45, 185, { fill: "#ffc94a", lip: "#c2410c" })); }],
  "r9-11-swarm": [1920, 1080, () => { reseed(37); return sun(960, 560, 300, SKY, .42) + svg(ridges([["#7fb8a0", 930, 34], ["#5f9f5a", 985, 18]])) + pic("swarmreal.army") + pic("swarmreal.hero", RIM)
      + svg(words("SWARM!", 960, 50, 225)); }],
  "r9-12-open-it": [1920, 1080, () => { reseed(83); return sun(960, 560, 280, MOON, .4) + svg(horizon(850, 1100)) + pic("eggreal.silver", RIM) + pic("eggreal.diamond", RIM) + pic("eggreal.golden", halo("#ffe9b2", 22)) + pic("eggreal.hero", RIM)
      + svg(words("OPEN IT!", 960, 40, 175, { fill: "#ffe9b2" }) + words("?", 165, 320, 150, { fill: "#dfe6ea", lip: "#7d8a93" }) + words("?", 1790, 320, 150, { fill: "#bff0ff", lip: "#3a86b8" })); }],
  // round 8: the swarm
  "r8-1-charge": [1920, 1080, () => { reseed(17); return sun(960, 380, 320, SKY) + svg(ridges([["#7fb8a0", 330, 24], ["#5f9f5a", 375, 16]])) + clipped("0 395px,1920px 395px,1920px 1080px,0 1080px", pic("stampede.ground", "filter:saturate(.82) brightness(.97)")) + pic("stampede.giants", halo("#ffe9b2", 8)) + pic("stampede.army") + pic("stampede.fliers", halo("#ffe9b2", 6)) + pic("stampede.hero", halo("#ffe9b2", 12)); }],
  "r8-2-ant-war": [1920, 1080, () => { reseed(37); return sun(960, 330, 300, SKY) + closer(1.17, 50, svg(ridges([["#7fb8a0", 330, 24], ["#5f9f5a", 375, 16]])) + clipped("0 395px,1920px 395px,1920px 1080px,0 1080px", pic("clash.ground", "filter:saturate(.82) brightness(.97)")) + pic("clash.army") + pic("clash.flung", halo("#ffe9b2", 6)) + pic("clash.lead", halo("#ffe9b2", 12))); }],
  "r8-3-one-to-thousand": [1920, 1080, () => { reseed(29); return sun(1300, 400, 330, SKY) + closer(1.17, 66, svg(ridges([["#7fb8a0", 480, 26], ["#5f9f5a", 535, 18]])) + clipped("0 560px,1920px 560px,1920px 1080px,0 1080px", pic("pour.ground", "filter:saturate(.82) brightness(.97)")) + pic("pour.hill") + pic("pour.army") + pic("pour.hero", halo("#ffe9b2", 13)))
      + clipped("0 0,700px 0,540px 1080px,0 1080px", sun(320, 520, 210, C.moon, .5) + `<div style="transform:translateX(-30px)">${pic("poor.ground") + svg(horizon(520, 580, "#0c1313", "#263c38")) + pic("poor.hero", halo("#f6ecbe", 8))}</div>`) + svg(slash("M702,-20 L542,1100", 30) + cutArrow([[430, 300], [570, 215], [800, 235]], 46, "#f0512c", "#8c2412")); }],
  "r7-1-common-to-titan": [1920, 1080, () => { reseed(41); return sun(1480, 360, 330) + svg(rootlet(120, -10, 210, C.ink) + rootlet(230, -10, 120, C.ink) + poly(close(ridge(-20, 1960, 890, { steps: 13, rough: 26 }), 1100), C.rim)) + pic("climb.titan", halo("#ffe9b2", 14)) + pic("climb.steps") + pic("climb.cast", halo("#ffe9b2", 7))
      + svg(dark(975, 12) + cutting("COMMON", 385, 480, 122, { fill: "#dfe6ea", lip: "#7d8a93" }) + cutArrow([[765, 565], [930, 548], [1090, 445]], 50, C.light, C.clay) + cutting("TITAN", 680, 65, 250, { fill: "#4be8cb", lip: "#0d7768" })); }],
  "r7-2-grow": [1920, 1080, () => grow(sun(985, 370, 270, SKY), [["#7fb8a0", 335, 26], ["#5f9f5a", 385, 20], ["#4c8f35", 425, 10]], pic("city.ground", "filter:saturate(.82) brightness(.97)"))],
  "r7-2-grow-earth": [1920, 1080, () => grow(sun(985, 370, 270), [["#c8743c", 345, 26], ["#b5602f", 395, 18], ["#dc9150", 440, 9]], KEY + pic("city.ground", "filter:url(#key)"))],
  "r7-3-poor-to-rich": [1920, 1080, () => { reseed(29); return sun(1340, 420, 330, SKY) + svg(ridges([["#7fb8a0", 600, 26], ["#5f9f5a", 655, 18], ["#4c8f35", 700, 9]])) + clipped("0 715px,1920px 715px,1920px 1080px,0 1080px", pic("hive.ground", "filter:saturate(.82) brightness(.97)")) + pic("hive.back") + pic("hive.royal", halo("#ffe9b2", 20)) + pic("hive.army") + pic("hive.hero", halo("#ffe9b2", 13))
      + clipped("0 0,760px 0,600px 1080px,0 1080px", sun(350, 520, 210, C.moon, .5) + pic("poor.ground") + svg(horizon(520, 580, "#0c1313", "#263c38")) + pic("poor.hero", halo("#f6ecbe", 8))) + svg(slash("M762,-20 L602,1100", 30) + rate("+2/", 340, 70, 180, { fill: "#f6ecbe", lip: "#688770" }) + rate("+4.16B/", 1330, 60, 196, { fill: "#a6dc4c", lip: "#3f6d24" }) + cutArrow([[430, 420], [560, 340], [735, 372]], 44, "#f0512c", "#8c2412")); }],
  "r7-4-attack": [1920, 1080, () => { reseed(53); return pic("siege") + pic("siege.flag") + pic("siege.lead", halo("#ffe9b2", 9)) + pic("siege.bars")
      + svg(sparks(1190, 590) + cutting("ATTACK!", 510, 55, 170) + captureBar(165, 300, 525, 62, .42, "#1f7bff", "#eb2a22")); }],
  "r6-1-ant-army": [1920, 1080, () => { reseed(11); return sun(1250, 400, 300) + svg(poly(close(ridge(-20, 1960, 325, { steps: 12, rough: 24 }), 700), C.rim)) + pic("legion.ground") + svg(poly(close(ridge(-20, 1960, 350, { steps: 14, rough: 14 }), 415), C.ink)) + pic("legion.army") + pic("legion.hero", halo("#ffe9b2", 14))
      + svg(cutting("ANT ARMY", 960, 48, 215)); }],
  "r6-2-tiny-to-huge": [1920, 1080, () => { reseed(23); const left = "0 0,700px 0,560px 1080px,0 1080px";
    return sun(1330, 360, 330) + pic("towers.ground") + pic("towers.back") + pic("towers.royal", halo("#ffe9b2", 20)) + pic("towers.army") + pic("towers.hero", halo("#ffe9b2", 13))
      + clipped(left, sun(330, 560, 200, C.moon, .5) + pic("tiny.ground") + pic("tiny.hero", halo("#f6ecbe", 5))) + svg(slash("M702,-20 L558,1100") + cutting("TINY", 320, 70, 150, { fill: "#f6ecbe", lip: "#688770" }) + cutting("HUGE", 1400, 45, 210)); }],
  "r6-3-three-steps": [1920, 1080, () => { reseed(5); const price = (n, x, h) => { const w = textW(n, h) + h * 1.3; return `<g stroke="${C.ink}" stroke-width="22" stroke-linejoin="bevel">${flat("sugar", x - w / 2, 55, h * 1.05, C.ink, C.ink)}</g>` + flat("sugar", x - w / 2, 55, h * 1.05, C.light, C.clay) + cutting(n, x + h * .65, 60, h); };
    return clipped("0 0,560px 0,600px 1080px,0 1080px", sun(290, 620, 190, C.moon, .5)) + clipped("560px 0,1100px 0,1060px 1080px,600px 1080px", sun(830, 560, 210, DAY, .4)) + clipped("1100px 0,1920px 0,1920px 1080px,1060px 1080px", sun(1500, 520, 330, C.glow, .34))
      + svg(dark(965, 12)) + [["one", "0 0,560px 0,600px 1080px,0 1080px"], ["two", "560px 0,1100px 0,1060px 1080px,600px 1080px"], ["three", "1100px 0,1920px 0,1920px 1080px,1060px 1080px"]].map(([n, p]) => clipped(p, pic("ladder." + n, halo("#ffe9b2", 9)))).join("") + svg(slash("M560,-10 L600,1090") + slash("M1100,-10 L1060,1090") + price("750", 275, 120) + price("1.2M", 830, 112) + price("5T", 1500, 165)); }],
  "r6-4-one-in-5000": [1920, 1080, () => { reseed(31); return sun(1400, 450, 370) + svg(rootlet(1830, -10, 260, C.ink) + rootlet(1730, -10, 150, C.ink)) + pic("first.hero", halo("#ffffff", 16))
      + svg(dark(930, 16) + shade(200, 940, .62, C.ink, { step: .1 }) + shade(560, 940, .7, C.ink, { step: .5, load: C.rust }) + cutting("1 IN", 470, 110, 190) + cutting("5,000", 470, 365, 208)); }],
  "r5-1-rich-to-poor": [1920, 1080, () => bg("linear-gradient(#ff8a00,#ffd21a 60%,#fff2a0)") + `<div>${svg(rays(480, 480, "#ffffff", 20, .4))}</div>` + glow(480, 460, 620, "#fffbd0cc") + pic("fall.gold") + pic("fall.hero", halo("#ffffff", 13))
      + clipped("1010px 0,1920px 0,1920px 1080px,1090px 1080px", bg("linear-gradient(#1c2434,#46566e 60%,#66758a)") + svg(rain) + pic("fall.stone") + pic("fall.poor", halo("#dce8ff", 10)))
      + svg(`<path d="M1008,-20 L1092,1100" stroke="#140a10" stroke-width="42"/><path d="M1008,-20 L1092,1100" stroke="#fff" stroke-width="24"/>` + text(300, 195, 190, "RICH", GREEN, { rot: -4 }) + text(1500, 225, 215, "POOR", ["#ffffff", "#9aa6b6"], { rot: 4 }) + arrow("M860,400 Q1040,330 1190,480", "1190,480", 50, "#ff2020", 46)) + vig],
  "r5-2-noob-pro-hacker": [1920, 1080, () => bg("linear-gradient(#1f9dff,#a8ecff)", "right:auto;width:640px") + bg("linear-gradient(#ff9a00,#ffe23a)", "left:640px;width:640px") + bg("#020a04", "left:1280px;width:640px")
      + clipped("0 0,1280px 0,1280px 1080px,0 1080px", svg(rays(320, 640, "#ffffff", 16, .22, 1100))) + clipped("640px 0,1280px 0,1280px 1080px,640px 1080px", svg(rays(960, 640, "#ffffff", 16, .4, 1100))) + svg(code(1290, 1920)) + glow(1600, 640, 420, "#ff1a1acc")
      + pic("noob.base") + clipped("0 0,640px 0,640px 1080px,0 1080px", pic("noob.noob", halo("#ffffff", 11))) + clipped("640px 0,1280px 0,1280px 1080px,640px 1080px", pic("noob.pro", halo("#ffffff", 14))) + clipped("1280px 0,1920px 0,1920px 1080px,1280px 1080px", pic("noob.hacker", halo("#3aff4a", 20)))
      + svg(`<path d="M640,0 V1080 M1280,0 V1080" stroke="#140a10" stroke-width="30"/><path d="M640,0 V1080 M1280,0 V1080" stroke="#fff" stroke-width="14"/>` + bar(0, 632, "NOOB", 165) + bar(648, 624, "PRO", 165) + bar(1288, 632, "HACKER", 134))],
  "r5-3-pov": [1920, 1080, () => sky("pov", 960, 420, "#ffffff", 20, .3, 44, 56) + glow(960, 420, 620, "#fff6c0aa") + pic("pov.back") + pic("pov.army", halo("#ffffff", 5)) + pic("pov.boss", halo("#ffffff", 13)) + pic("pov.food", halo("#ffffff", 8)) + pic("pov.hands", halo("#ffffff", 6)) + vig],
  "r5-icon-1-rich-poor": [1024, 1024, () => bg("linear-gradient(#2a3448,#7a8aa2)") + clipped("0 0,512px 0,512px 1024px,0 1024px", pic("iconbroke.hero", halo("#dce8ff", 10)))
      + clipped("512px 0,1024px 0,1024px 1024px,512px 1024px", bg("linear-gradient(#ff2a1a,#ff8a1a)") + svg(rays(512, 560, "#ffe45a", 16, .4, 1200)) + pic("iconking.hero", halo("#fff2a0", 14))) + svg(`<path d="M512,-10 V1034" stroke="#140a10" stroke-width="26"/><path d="M512,-10 V1034" stroke="#fff" stroke-width="13"/>`)],
  "r5-icon-2-scream": icon("iconscream", "radial-gradient(circle at 50% 55%,#ffe03a,#ff3a1a 55%,#b00020)", "#fff0a0", .35, "#ffffff"),
  "r5-icon-3-storm-queen": icon("iconqueen", "radial-gradient(circle at 50% 50%,#fff27a,#ff9a10 50%,#f04a00)", "#ffffff", .3, "#ffffff"),
  "r5-icon-4-venom": icon("iconvenom", "radial-gradient(circle at 50% 55%,#2aff5a,#067a2a 50%,#02140a)", "#0a2a10", .45, "#b8ff9a"),
  "r4-1-broke": [1920, 1080, () => sky("future", 1330, 430, "#f4ffb0", 20, .34, 56, 70) + glow(1330, 460, 760, "#ffe45acc") + pic("future.hill") + pic("future.giant", halo("#fff2a0", 24)) + pic("future.hero", halo("#ffffff", 10))
      + svg(text(445, 480, 215, "BROKE", ["#ffffff", "#aeb8c4"], { rot: -4, plug: [[438, 408, 30], [640, 392, 16]] })) + vig],
  "r4-2-grow": [1920, 1080, () => sky("grow", 1400, 430, "#fff8d0", 20, .32, 52, 66) + glow(1400, 420, 760, "#ffdc4aee") + `<div style="mix-blend-mode:multiply;background:linear-gradient(90deg,#46508a,#fff 52%)"></div>` + pic("grow.royal", halo("#fff2a0", 22)) + pic("grow.hero", halo("#ffffff", 10))
      + svg(text(290, 540, 230, "1", WHITE) + text(660, 400, 250, "1K", ["#8fe0ff", "#1f7dff"]) + text(1700, 290, 300, "1B", GREEN)) + vig],
  "r4-3-zap": [1920, 1080, () => sky("storm", 1430, 640, "#d8a0ff", 20, .3, 56, 70) + glow(1430, 700, 700, "#7ae8ffcc") + pic("storm.army") + glow(1450, 850, 330, "#dffaffee") + bolts + pic("storm.queen", halo("#8af0ff", 20)) + pic("storm.flung", halo("#ffffff", 9))
      + svg(text(1430, 330, 300, "ZAP!", GOLD, { rot: -5, edge: "#8a20ff", stroke: .24 })) + vig],
  "r4-4-rivals": [1920, 1080, () => `<div style="background:linear-gradient(90deg,#c00018,#ff5a28 49.5%,#28b4ff 49.6%,#0038d0)"></div><div>${svg(rays(960, 640, "#ffffff", 22, .22))}</div>` + glow(960, 640, 520, "#fff6c0ee") + `<div style="-webkit-mask-image:linear-gradient(transparent 68%,#000 74%)">${pic("rivals")}</div>` + `<div style="background:linear-gradient(transparent 72%,#46b81c99 80%)"></div>` + pic("rivals.army") + `<div style="${halo("#ffffff", 12)}">${pic("rivals.rival")}${pic("rivals.hero")}</div>`
      + svg(text(945, 240, 236, "REVENGE!", GOLD, { rot: -3, stroke: .24 })) + vig],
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
const wide = have.filter(([n]) => !n.includes("icon")), icons = have.filter(([n]) => n.includes("icon"));
const im = (n, w, r = 8) => `<img src="${src[n]}" style="width:${w}px;border-radius:${r}px;display:block">`, row = s => `<div style="display:flex;flex-wrap:wrap;gap:20px;align-items:flex-end;margin-bottom:24px">${s}</div>`, cap = s => `<div style="color:#bbb;font-size:18px;margin-bottom:10px">${s}</div>`;
const tall = wide.length > 6 ? 90 + Math.ceil(wide.length / 2) * 420 + Math.ceil(wide.length / 4) * 193 : icons.length > 2 ? 1300 : 1250;
await snap(1500, tall, `<div style="padding:30px;width:1500px;height:${tall}px"><div style="display:grid;grid-template-columns:710px 710px;gap:20px;margin-bottom:24px">${wide.map(([n]) => im(n, 710, 12)).join("")}</div>`
  + `<div style="display:flex;gap:40px"><div>${cap(icons.length ? "Icons" : "")}${row(icons.map(([n]) => im(n, icons.length > 2 ? 205 : 300, 14)).join(""))}</div><div>${cap(`Front-page size: wide at ${+round > 5 ? 300 : 150} px`)}${row(wide.map(([n]) => im(n, +round > 5 ? 300 : 150)).join(""))}${(icons.length ? cap(`Icons at ${icons.length > 2 ? 118 : 150} px and 64 px`) : "")}${row(icons.map(([n]) => im(n, icons.length > 2 ? 118 : 150)).join("") + (icons.length > 2 ? `</div><div style="display:flex;gap:20px">` : "") + icons.map(([n]) => im(n, 64)).join(""))}</div></div></div>`, join(out, "contact.png"));
await browser.close();
