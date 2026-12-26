// The trailer's drawn pictures. Every sequence is frames at 60 a second with see-through parts, laid over the film by
// cut.ps1; LEAD (there: $LEAD) is how many of its frames come before the cut.
import { C, LEAF, ant, cutText, line, poly, reseed, slab, textW } from "./kit.mjs";
const ask = new URLSearchParams(location.search), tall = ask.get("tall") === "1", only = ask.get("only").split(",");
const W = tall ? 1080 : 1920, H = tall ? 1920 : 1080, FAR = Math.hypot(W, H) / 2, pre = tall ? "tall_" : "";
const canvas = (w, h) => Object.assign(document.createElement("canvas"), { width: w, height: h });
const sheet = canvas(W, H), g = sheet.getContext("2d"), part = canvas(W, H), p = part.getContext("2d");
const post = (path, body) => fetch("/" + path, { method: "POST", body });
const clamp = (x, a = 0, b = 1) => Math.max(a, Math.min(b, x)), ease = u => (u = clamp(u), u * u * (3 - 2 * u)), out3 = u => 1 - (1 - clamp(u)) ** 3;
const two = n => String(n).padStart(3, "0");
async function picture(svg, w = W, h = H) {
  const i = new Image();
  i.src = "data:image/svg+xml;charset=utf-8," + encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}">${svg}</svg>`);
  await i.decode(); return i;
}
async function save(c, path) { const b = await new Promise(r => c.toBlob(r, "image/png")); const a = await post(path, b); if (!a.ok) throw Error(path); }
// Every frame is drawn `times` times over the time the shutter is open, and laid on itself: motion blur.
async function sequence(name, frames, paint, times = 4) {
  for (let f = 0; f < frames; f++) {
    g.clearRect(0, 0, W, H); g.globalCompositeOperation = "lighter"; g.globalAlpha = 1 / times;
    for (let k = 0; k < times; k++) { p.setTransform(1, 0, 0, 1, 0, 0); p.globalAlpha = 1; p.globalCompositeOperation = "source-over"; p.clearRect(0, 0, W, H); await paint(p, f + k / times * 0.6); g.drawImage(part, 0, 0); }
    g.globalAlpha = 1; await save(sheet, `${pre}${name}/${two(f)}.png`);
  }
}
let seed = 3; const rnd = (a, b) => { seed = seed * 16807 % 2147483647; return a + (b - a) * seed / 2147483647; };
const trace = (c, pts) => { c.beginPath(); pts.forEach((q, i) => i ? c.lineTo(q[0], q[1]) : c.moveTo(q[0], q[1])); c.closePath(); };
const disc = (c, x, y, r) => { c.beginPath(); c.arc(x, y, Math.max(0, r), 0, 7); };

////////////////////////////////////////////////////////////////// words
const STYLE = { fill: C.light, lip: C.clay, edge: C.ink, tilt: 3 };
const lettering = (s, h, n, more = {}) => { reseed(n); return cutText(s, h * .3, h * .3, h, { ...STYLE, ...more }); };
async function word(name, s, h) {
  const w = 2 * Math.ceil((textW(s, h) + h * .6) / 2), tallness = 2 * Math.ceil(h * .85), c = canvas(w, tallness);
  c.getContext("2d").drawImage(await picture(lettering(s, h, 11), w, tallness), 0, 0); await save(c, name + ".png");
}
async function words() {
  for (const s of ["BUILD", "GROW", "HATCH", "FIGHT", "PROSPER", "COMPETE", "SURVIVE", "PRESTIGE"]) await word(s.toLowerCase(), s, 170);
  await word("standin", "OLD CLIP, NEW SHOT COMES HERE", 34);
  const h = 92, w = 2 * Math.ceil((textW("PLAY NOW", h) + 130) / 2), c = canvas(w, 190); reseed(5);
  c.getContext("2d").drawImage(await picture(slab(14, 14, w - 28, 146, { fill: C.light, lip: C.clay, lipH: 14, edge: C.ink, edgeW: 8, cut: 14, wob: 4 }) + cutText("PLAY NOW", w / 2, 41, h, { fill: C.ink, align: "c", tilt: 2 }), w, 190), 0, 0);
  await save(c, "play.png");
}

////////////////////////////////////////////////////////////////// the opening: an ant carries a leaf, the sun opens into the game
const crooked = (y, wob, n) => { reseed(n); seed = n; return Array.from({ length: 13 }, (_, i) => [W * (i / 12 * 1.1 - .05), y + rnd(-wob, wob)]); };
function earth(c, top, n) { const e = crooked(top, 13, n); for (const [d, col] of [[0, C.rim], [11, C.ink]]) { trace(c, [...e.map(q => [q[0], q[1] + d]), [W * 1.05, H * 1.4], [-W * .05, H * 1.4]]); c.fillStyle = col; c.fill(); } }
async function light() {
  const sx = W * (tall ? .5 : .62), sy = H * (tall ? .36 : .42), r0 = tall ? 250 : 270, step = tall ? 150 : 135, k = tall ? 2.1 : 2.5, floor = H * (tall ? .74 : .82);
  await sequence("light", 84, async (c, f) => {
    const t = f / 60, open = clamp((t - .72) / .5) ** 2.4, grow = 1 + .06 * t + open * (FAR * 1.75 / r0 - 1), sink = ease((t - 1.0) / .36);
    c.fillStyle = C.glow[0]; c.fillRect(0, 0, W, H);
    for (let i = 7; i >= 1; i--) { disc(c, sx, sy, (r0 + step * i) * grow); c.fillStyle = C.glow[8 - i]; c.fill(); }
    disc(c, sx, sy, r0 * grow); c.fillStyle = C.light; c.fill();
    const seen = clamp((t - .74) / .2); if (seen > 0) { c.globalCompositeOperation = "destination-out"; c.globalAlpha = seen; c.fill(); c.globalAlpha = 1; c.globalCompositeOperation = "source-over"; }
    c.translate(0, sink * H * .75); earth(c, floor, 21);
    c.drawImage(await picture(ant(sx - W * .16 + t * W * .15, floor + 12, k, C.ink, { step: t * 2.1 % 1, load: C.rust })), 0, 0);
    c.setTransform(1, 0, 0, 1, 0, 0);
  }, 2);
}

////////////////////////////////////////////////////////////////// ways through a cut, growing out of the middle
const blob = (n, far) => { seed = n; return Array.from({ length: 13 }, (_, i) => { const a = (i + rnd(-.25, .25)) / 13 * 6.2832, r = rnd(.86, 1.14); return [Math.cos(a) * r * far, Math.sin(a) * r * far]; }); };
const star = () => Array.from({ length: 10 }, (_, i) => { const a = (i / 10 - .25) * 6.2832, r = i % 2 ? .56 : 1; return [Math.cos(a) * r, Math.sin(a) * r]; });
// shapes: one behind the other, each `gap` frames later; the last is the next clip. All have passed the edge `after` frames past the cut.
const through = (name, lead, after, colors, shape, need, turn) => sequence(name, lead + after, (c, f) => {
  const gap = (after - 3) / colors.length, rate = Math.log(FAR * need / 14) / (lead - 1);
  for (let i = 0; i <= colors.length; i++) {
    const late = f - i * gap; if (late < 0) continue;
    const r = 14 * Math.exp(rate * late), hole = i === colors.length;
    c.save(); c.translate(W / 2, H / 2); c.rotate(turn * (late / lead - 1) + i * (turn > .5 ? 0 : 1.1)); c.scale(r, r); trace(c, shape(i)); c.restore();
    if (hole) { c.fillStyle = C.light; c.fill(); if (f >= lead) { c.globalCompositeOperation = "destination-out"; c.globalAlpha = clamp((f - lead) / 7 + .2); c.fill(); c.globalAlpha = 1; c.globalCompositeOperation = "source-over"; } }
    else { c.fillStyle = colors[i]; c.fill(); }
  }
});
const tunnel = () => through("tunnel", 22, 20, [C.ink, "#2b1712", "#4d2317", C.rim, C.clay, C.glow[4]], i => blob(31 + i * 7, 1), 1.25, .3);
const burst = () => through("star", 18, 18, [C.light, C.glow[6], C.glow[4], C.clay, C.rust], star, 2.0, 1.1);

////////////////////////////////////////////////////////////////// the picture cracks like dry ground and falls apart
async function shatter() {
  const lead = 38, after = 34, from = new Image(); from.src = `/${pre}broken.png`; await from.decode();
  const mx = W * .5, my = H * .62, S = 9, R = [0, .3, .78, 1.75].map(r => r * FAR * 1.25);
  seed = 77; const at = R.map((r, j) => Array.from({ length: S }, (_, i) => { const a = (i + (j % 2) * .5 + rnd(-.42, .42)) / S * 6.2832, q = r * rnd(.62, 1.38); return [mx + Math.cos(a) * q, my + Math.sin(a) * q]; }));
  // every edge is a broken line; its two plates share it
  const known = {}, edge = (a, b) => { const key = [a, b].map(v => v.map(Math.round).join()).sort().join("|"); if (!known[key]) { const from = a[0] + a[1] * 7 < b[0] + b[1] * 7, [s, e] = from ? [a, b] : [b, a], l = Math.hypot(e[0] - s[0], e[1] - s[1]), nx = (s[1] - e[1]) / l, ny = (e[0] - s[0]) / l; known[key] = { from: s, pts: [.22, .41, .6, .82].map(u => { const o = l * rnd(-.085, .085); return [s[0] + (e[0] - s[0]) * u + nx * o, s[1] + (e[1] - s[1]) * u + ny * o]; }) }; }
    const k = known[key]; return k.from === a || (k.from[0] === a[0] && k.from[1] === a[1]) ? k.pts : [...k.pts].reverse(); };
  const jagged = pts => pts.flatMap((a, i) => [a, ...edge(a, pts[(i + 1) % pts.length])]);
  const plates = []; for (let j = 0; j < R.length - 1; j++) for (let i = 0; i < S; i++) { const n = (i + 1) % S, pts = j ? [at[j][i], at[j][n], at[j + 1][n], at[j + 1][i]] : [[mx, my], at[1][n], at[1][i]];
    const x = pts.reduce((s, q) => s + q[0], 0) / pts.length, y = pts.reduce((s, q) => s + q[1], 0) / pts.length; plates.push({ pts: jagged(pts), x, y, d: Math.hypot(x - mx, y - my), spin: rnd(-2.2, 2.2), push: rnd(.8, 1.35) }); }
  plates.sort((a, b) => b.d - a.d);
  await sequence("shatter", lead + after, (c, f) => {
    if (f < lead) { // the cracks run outwards, with light under them
      const reach = out3(f / (lead - 8)) * FAR * 1.6, wide = 3 + 13 * ease(f / lead) ** 2;
      c.save(); disc(c, mx, my, reach); c.clip(); c.lineJoin = "bevel";
      for (const [w, col] of [[wide + 9, C.ink], [wide, C.glow[5]], [wide * .4, C.light]]) { c.lineWidth = w; c.strokeStyle = col; c.beginPath(); for (const q of plates) { q.pts.forEach((v, i) => i ? c.lineTo(v[0], v[1]) : c.moveTo(v[0], v[1])); c.closePath(); } c.stroke(); }
      c.restore(); return;
    }
    const t = (f - lead) / 60;
    for (const q of plates) {
      const u = Math.max(0, t - q.d / FAR * .07), ang = Math.atan2(q.y - my, q.x - mx), go = u * 2100 * q.push + u * u * 2600, k = 1 + u * 1.5;
      c.save(); c.translate(q.x + Math.cos(ang) * go, q.y + Math.sin(ang) * go + 2600 * u * u); c.rotate(q.spin * u * 2.4); c.scale(k, k); c.translate(-q.x, -q.y);
      c.save(); c.translate(0, 16); trace(c, q.pts); c.fillStyle = C.rim; c.fill(); c.restore();
      trace(c, q.pts); c.save(); c.clip(); c.drawImage(from, 0, 0, W, H); c.restore(); c.lineWidth = 5; c.strokeStyle = C.glow[5]; c.stroke(); c.restore();
    }
  });
}

////////////////////////////////////////////////////////////////// the end: the name fills with light as on the loading screen
async function end() {
  const rows = tall ? ["BUILD AN", "ANT", "COLONY!"] : ["BUILD AN", "ANT COLONY!"], h = tall ? 168 : 182, gap = h * 1.32, top = tall ? H * .23 : H * .13;
  const draw = async lit => picture(rows.map((s, i) => { reseed(40 + i); return cutText(s, W / 2, top + i * gap, h, { ...STYLE, align: "c", ...(lit ? {} : { fill: "#8a6d52", lip: "#55250f" }) }); }).join(""));
  const on = await draw(true), off = await draw(false), widths = rows.map(s => textW(s, h)), all = widths.reduce((a, b) => a + b), floor = H * (tall ? .9 : .885);
  await sequence("end", 132, async (c, f) => {
    const t = f / 60, rise = out3((t - .15) / .4);
    c.translate(0, (1 - rise) * H * .2); earth(c, floor, 52);
    let line_ = ""; for (let i = 0; i < 6; i++) line_ += ant(W * (-.12 + i * .2) + t * W * .07, floor + 8, i === 3 ? .62 : .42, C.ink, { step: (t * 2.3 + i * .37) % 1, load: i === 3 ? C.rust : undefined });
    c.drawImage(await picture(line_), 0, 0); c.setTransform(1, 0, 0, 1, 0, 0);
    const s = t < .3 ? 0 : t < .44 ? .5 + .57 * (t - .3) / .14 : t < .56 ? 1.07 - .07 * (t - .44) / .12 : 1; if (!s) return;
    const mid = top + (rows.length * gap) / 2; c.translate(W / 2, mid); c.scale(s, s); c.translate(-W / 2, -mid); c.drawImage(off, 0, 0);
    let lit = ease((t - .5) / .85) * all;
    rows.forEach((_, i) => { const w = clamp(lit / widths[i]) * widths[i]; lit -= w; if (w <= 0) return; const x = (W - widths[i]) / 2, more = w >= widths[i] ? 60 : 0, y = top + i * gap - h * .16; c.save(); c.beginPath(); c.rect(x - 60, y, w + 60 + more, gap); c.clip(); c.drawImage(on, 0, 0); c.restore(); });
  }, 1);
}
try { for (const name of only) await ({ words, light, tunnel, star: burst, shatter, end })[name](); await post("done", ""); } catch (e) { await post("failed", String(e.stack)); }
