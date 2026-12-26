// UI direction C, "Matchbox": printed labels and tickets, two inks on cream paper, bars made of matches.
import { svg, slab, poly, line, cutText, textW, say, icon, model, reseed, rnd } from "./kit.mjs";
const PAPER = "#f6e2b0", SHADE = "#d8bd84", INK = "#1d1512", GROUND = "#17100e", CLAY = "#b5432a", DARK = "#6b2413", PALE = "#e3cb93", STICK = "#a87a45";
const PAIR = { Common: [INK, "#a08a62"], Rare: ["#15433f", "#6da394"], Epic: ["#43214b", "#ad7da6"], Legendary: ["#6b2413", "#d58b41"],
  Uncommon: ["#2f4a22", "#93a563"], Mythic: ["#74203a", "#cf8090"], Secret: ["#26324f", "#8795b5"], Divine: ["#6a4a0c", "#d3ac45"], Titan: ["#0f3a36", "#c2683c"] };
const T = (s, x, y, h, o = {}) => cutText(s, x, y, h, { fill: INK, tilt: 2, ...o });
const S = (s, x, y, size, o = {}) => say(s, x, y, size, { fill: INK, ...o });
const box = (x, y, w, h, fill, extra = "") => `<rect x="${x}" y="${y}" width="${w}" height="${h}" fill="${fill}" ${extra}/>`;
const paper = (x, y, w, h, o = {}) => slab(x, y, w, h, { fill: PAPER, lip: SHADE, lipH: 4, cut: 4, wob: 1.3, ...o });
const rule = (x, y, w, h, c, t = 2) => box(x, y, w, h, "none", `stroke="${c}" stroke-width="${t}"`);
const ruled = (x, y, w, h, c, k = 1) => rule(x + 5 * k, y + 5 * k, w - 10 * k, h - 10 * k, c, 2.4 * k) + rule(x + 9 * k, y + 9 * k, w - 18 * k, h - 18 * k, c, k);
// A picture in two inks, the second a little out of place.
const print = (n, x, y, s, [a, b], pap = PAPER) => icon(n, x + s * .05, y + s * .04, s, b, b, b) + icon(n, x, y, s, a, pap, b);
const perf = (x, y0, y1, c = INK) => { let s = ""; for (let y = y0; y < y1 - 3; y += 8) s += box(x - 1, y, 2, 4, c); return s; };
// A bar made of matches: `done` of n are there, the rest are only a pale print.
const matches = (x, y, w, h, n, done, { off = PALE, head = CLAY, stick = STICK } = {}) => { let s = ""; const step = w / n;
  for (let i = 0; i < n; i++) { const m = x + i * step + step / 2, l = rnd() * 1.5, t = Math.max(2.5, h * .13), on = i < done;
    s += poly([[m - t / 2 + l, y + h * .3], [m + t / 2 + l, y + h * .3], [m + t / 2, y + h], [m - t / 2, y + h]], on ? stick : off) + poly([[m - t + l, y + 1], [m + t * .8 + l, y], [m + t + l, y + h * .36], [m - t * .9 + l, y + h * .38]], on ? head : off); } return s; };
const rays = (x, y, w, h, cx, cy, n, color) => { const id = "r" + Math.floor(rnd(0, 1e9)), R = w + h; let s = `<clipPath id="${id}"><rect x="${x}" y="${y}" width="${w}" height="${h}"/></clipPath><g clip-path="url(#${id})">`;
  for (let i = 0; i < n; i++) { const a = i / n * Math.PI * 2, d = Math.PI / n / 1.05; s += poly([[cx, cy], [cx + R * Math.cos(a), cy + R * Math.sin(a)], [cx + R * Math.cos(a + d), cy + R * Math.sin(a + d)]], color); } return s + "</g>"; };
const gon = (cx, cy, r, n, fill) => poly(Array.from({ length: n }, (_, i) => { const a = (i + .5) / n * Math.PI * 2, q = r * rnd(.97, 1.03); return [cx + q * Math.cos(a), cy + q * Math.sin(a)]; }), fill);
const robux = (x, y, s, c, hole) => poly([0, 1, 2, 3, 4, 5].map(i => [x + s / 2 + s / 2 * Math.sin(i * Math.PI / 3), y + s / 2 - s / 2 * Math.cos(i * Math.PI / 3)]), c) + box(x + s * .36, y + s * .36, s * .28, s * .28, hole);
const roblox = () => `<g opacity=".4">${[12, 62].map(x => box(x, 4, 44, 40, "#101010")).join("")}</g>`;
const touch = () => `<g fill="none" stroke="#fff" stroke-opacity=".4" stroke-width="2"><circle cx="78" cy="296" r="56"/><circle cx="78" cy="296" r="22"/><circle cx="757" cy="320" r="42"/></g>` + S("jump", 757, 324, 12, { fill: "#ffffff99", align: "c" });
const badge = (s, cx, cy, h) => { const w = textW(s, h) + h * 1.1; return slab(cx - w / 2, cy - h * .95, w, h * 1.9, { fill: CLAY, cut: 3, wob: 1 }) + T(s, cx, cy - h / 2, h, { fill: PAPER, align: "c" }); };

// One roll of tickets: [word, picture, badge, percent]
function roll(x, y, w, h, list, { pic = 26, word = 12, keys } = {}) { let s = paper(x, y, w * list.length, h);
  list.forEach(([t, ic, b, pct], i) => { const l = x + i * w, m = l + w / 2; if (i) s += perf(l, y + 3, y + h - 2);
    s += print(ic, m - pic / 2 - (pct ? pic * .28 : 0), y + h * .13, pic, PAIR.Legendary) + S(t, m, y + h * .9, word, { align: "c" });
    if (keys?.[i]) s += S(keys[i], l + 8, y + 21, 15, { fill: "#7a5c33" });
    if (b) s += badge(b, l + w - pic * .42, y + 2, word * .82); if (pct) s += S(pct, l + w - 3, y + h * .2 + 1, word * .92, { align: "r", fill: CLAY }); }); return s; }
const strip = (x, y, w, h, t) => { let s = paper(x, y, w.reduce((a, b) => a + b), h), l = x; w.forEach((q, i) => { if (i) s += perf(l, y + 3, y + h - 2); s += T(["BUY", "MY MOUND", "SELL"][i], l + q / 2, y + (h - t) / 2, t, { align: "c", fill: [PAIR.Rare[0], INK, CLAY][i] }); l += q; }); return s; };
const attack = (x, y, w, h) => slab(x, y, w, h, { fill: INK, lip: CLAY, lipH: 4, cut: 4, wob: 1.5 }) + rule(x + 5, y + 5, w - 10, h - 10, PAPER, 1.4) + icon("army", x + w * .08, y + h * .22, h * .56, PAPER, PAPER, "#d58b41") + T("ATTACK", x + w * .36, y + h * .2, h * .32, { fill: PAPER }) + S("Poppy Lab", x + w * .36, y + h * .82, h * .27, { fill: PAPER });
// The next thing to do: the only red label on the screen.
const goal = (x, y, w, h, k) => slab(x, y, w, h, { fill: CLAY, lip: DARK, lipH: 4 * k, cut: 5, wob: 1.6 }) + ruled(x, y, w, h, PAPER, .75 * k) + S("Next", x + 16 * k, y + 21 * k, 12 * k, { fill: PAPER }) + S("Build 4 foragers", x + 16 * k, y + 40 * k, 17 * k, { fill: PAPER }) + matches(x + w - 58 * k, y + 11 * k, 46 * k, 17 * k, 4, 2, { head: INK, stick: PAPER, off: "#8f3320" }) + S("2/4", x + w - 15 * k, y + 42 * k, 14 * k, { fill: PAPER, align: "r" });
const MENU = [["Shop", "shop"], ["Quests", "quests", "13"], ["Skills", "skills"], ["Prestige", "prestige", null, "62%"], ["Stash", "stash"], ["Move", "move"], ["Army", "army"], ["More", "worker"]];

function hudPhone() { reseed(11); let s = roblox() + touch();
  s += strip(244, 6, [84, 156, 84], 44, 18) + goal(8, 54, 214, 50, 1);
  s += paper(634, 6, 170, 82) + ruled(634, 6, 170, 82, INK, .7) + print("sugar", 646, 16, 26, [INK, "#c9a662"]) + T("1.28M", 680, 19, 21) + print("amber", 647, 48, 14, PAIR.Legendary) + S("342", 666, 60, 14) + S("7.3K/20.5K", 794, 60, 13, { align: "r" }) + matches(646, 65, 146, 13, 14, 5);
  s += attack(660, 162, 144, 46) + paper(738, 218, 66, 46) + print("run", 761, 224, 20, PAIR.Rare) + S("Run", 771, 259, 13, { align: "c" });
  return svg(812, 375, s + roll(166, 310, 66, 57, MENU), true); }

function label(x, y, w, h, d) { const p = PAIR[d.rarity], m = x + w / 2, py = y + 48, ph = d.fact ? 117 : 132, t = Math.min(17, 17 * (w - 30) / textW(d.name, 17)); let s = paper(x, y, w, h, { lip: p[1] }) + ruled(x, y, w, h, p[0], .8);
  reseed(d.price.length * 97); s += T(d.name, m + 1.5, y + 15.5, t, { align: "c", fill: p[1], tilt: 0 }) + T(d.name, m, y + 14, t, { align: "c", fill: p[0], tilt: 0 });
  s += S(d.rarity, x + 15, y + 46, 12, { fill: p[0] }) + S(d.left ?? "", x + w - 15, y + 46, 12, { fill: CLAY, align: "r" });
  s += rays(x + 12, py + 3, w - 24, ph, m, py + 66, 14, p[1]) + box(x + 12, py + ph - 26, w - 24, 29, p[0]) + model(d.model, m - 66, py - 1, 132, ph - 1);
  if (d.fact) s += S(d.fact, m, y + 184, 13, { fill: p[0], align: "c" });
  const by = y + h - 58, rw = 62, sw = w - 30 - rw; s += slab(x + 12, by, sw, 45, { fill: p[0], cut: 3, wob: 1 }) + icon("sugar", x + 20, by + 13, 19, PAPER, p[1], PAPER) + T(d.price, x + 25 + sw / 2, by + 15, 15, { fill: PAPER, align: "c" });
  return s + rule(x + w - 11 - rw, by + 1, rw - 2, 43, p[0], 2) + robux(x + w - 5 - rw, by + 14, 17, p[0], PAPER) + T(d.robux, x + w - 21, by + 16, 13, { fill: p[0], align: "r" }); }
const dim = `<rect width="812" height="375" fill="#120b09" opacity=".62"/>`;
const shut = (x, y) => slab(x, y, 44, 44, { fill: CLAY, lip: DARK, lipH: 3, cut: 4, wob: 1.2 }) + icon("close", x + 13, y + 13, 18, PAPER);
function shop() { reseed(23); const X = 122, W = 684; let s = dim + roblox();
  s += T("SHOP", X + 6, 14, 27, { fill: PAPER, tilt: 4 }) + S("New stock in 3:04", X + 104, 33, 15, { fill: PAPER }) + icon("sugar", 548, 16, 21, PAPER, "#c9a662", PAPER) + T("1.28M", 576, 19, 16, { fill: PAPER }) + icon("amber", 658, 18, 18, "#d58b41", "#8a4a22", PAPER) + T("342", 682, 19, 16, { fill: PAPER }) + shut(760, 4);
  const tw = W / 6; ["Foragers", "Chambers", "Barracks", "Special", "Decor", "Passes"].forEach((t, i) => { const on = !i, x = X + i * tw, y = on ? 53 : 57; s += poly([[x + 7, y], [x + tw - 9, y + 1], [x + tw - 2, y + 10], [x + tw - 2, 104], [x + 1, 104], [x + 1, y + 9]], on ? PAPER : "#a98f5f") + S(t, x + tw / 2 - 1, 84, 16, { align: "c" }); });
  s += slab(X - 4, 100, W + 8, 271, { fill: GROUND, cut: 4, wob: 1.2 }) + box(X, 100, W, 4, PAPER) + `<clipPath id="shelf"><rect x="${X}" y="100" width="${W}" height="271"/></clipPath><g clip-path="url(#shelf)">`;
  [{ name: "MUD KILN", rarity: "Rare", model: "building_mud_kiln", left: "2 left", fact: "12 workers, 11.8K Sugar/min", price: "180K", robux: "49" }, { name: "HONEYPOT VAULT", rarity: "Epic", model: "building_honeypot_vault", price: "2.4M", robux: "99" },
    { name: "POLLEN WORKS", rarity: "Rare", model: "building_pollen_hive", price: "95K", robux: "49" }, { name: "CRUMB PILE", rarity: "Common", model: "building_crumb_pile", price: "", robux: "5" }]
    .forEach((d, i) => { s += label(X + 8 + i * 212, 111, 204, 248, d); });
  return svg(812, 375, s + "</g>", true); }

function prestige() { reseed(5); const X = 122, Y = 8, W = 630, H = 354, [a, b] = PAIR.Legendary, px = X + 14, py = Y + 14, pw = 292, ph = H - 28, hz = py + 268, r = 100, cy = hz + r - .62 * 2 * r; let s = dim + roblox();
  s += paper(X, Y, W, H, { lip: b }) + ruled(X, Y, W, H, a, 1) + box(px, py, pw, ph, b) + rays(px, py, pw, 268, px + 196, cy, 22, PAPER) + `<clipPath id="sun"><rect x="${px}" y="${py}" width="${pw}" height="268"/></clipPath><g clip-path="url(#sun)">` + gon(px + 190, cy, r, 12, PAPER) + "</g>";
  s += poly([[px, hz], [px + 90, hz - 8], [px + 190, hz + 2], [px + pw, hz - 6], [px + pw, py + ph], [px, py + ph]], a) + T("62%", px + 212, cy - 38, 40, { align: "c", fill: CLAY, tilt: 4 });
  const mound = (d, c) => poly([[px + 14 + d, hz + 16], [px + 50 + d, hz - 128], [px + 92 + d, hz - 132], [px + 136 + d, hz + 14]], c) + line([[px + 60 + d, hz - 126], [px + 46 + d, hz - 166], [px + 18 + d, hz - 174]], c, 9) + line([[px + 83 + d, hz - 126], [px + 97 + d, hz - 168], [px + 126 + d, hz - 176]], c, 9);
  s += mound(4, CLAY) + mound(0, a) + poly([[px + 56, hz + 16], [px + 64, hz - 32], [px + 86, hz - 33], [px + 95, hz + 16]], PAPER) + poly([[px + 57, hz - 92], [px + 70, hz - 88], [px + 67, hz - 74], [px + 55, hz - 78]], PAPER) + poly([[px + 91, hz - 93], [px + 79, hz - 89], [px + 82, hz - 75], [px + 94, hz - 79]], PAPER);
  s += S("The sun is up at 5B Sugar", px + pw / 2, hz + 44, 15, { align: "c", fill: PAPER });
  const cx = px + pw + 16, cw = X + W - 16 - cx; reseed(9); s += T("PRESTIGE", cx + 2, Y + 22, 33, { fill: b, tilt: 0 }) + T("PRESTIGE", cx, Y + 20, 33, { fill: a, tilt: 0 }) + S("You start over, but stronger", cx, Y + 78, 17, { fill: a });
  [["Sale income", "+25%", "sugar"], ["Shop luck", "+50%", "shop"], ["Queen luck", "+56%", "crown"]].forEach(([t, v, ic], i) => { const y = Y + 92 + i * 44; s += box(cx, y, cw, 1.6, a) + print(ic, cx + 4, y + 9, 26, [a, b]) + S(t, cx + 42, y + 28, 17, { fill: a }) + T(v, cx + cw - 4, y + 13, 20, { fill: CLAY, align: "r" }); });
  s += box(cx, Y + 224, cw, 1.6, a) + matches(cx, Y + 234, cw - 92, 34, 16, 10) + S("3.1B / 5B", cx + cw, Y + 257, 17, { align: "r", fill: a });
  s += slab(cx, Y + 282, cw, 52, { fill: PALE, cut: 4, wob: 1.4 }) + rule(cx + 5, Y + 287, cw - 10, 42, "#7a5c33", 1.6) + T("NOT YET", cx + cw / 2, Y + 298, 20, { fill: "#7a5c33", align: "c" });
  return svg(812, 375, s + shut(760, 8), true); }

function queens() { reseed(41); const X = 122, W = 684, [a, b] = PAIR.Rare; let s = dim + roblox();
  s += T("QUEEN'S COURT", X + 6, 14, 27, { fill: PAPER, tilt: 4 }) + icon("amber", 658, 18, 18, "#d58b41", "#8a4a22", PAPER) + T("342", 682, 19, 16, { fill: PAPER }) + shut(760, 4);
  const tw = W / 3; ["Invite", "My Queens", "Eggs"].forEach((t, i) => { const on = !i, x = X + i * tw, y = on ? 53 : 57; s += poly([[x + 7, y], [x + tw - 9, y + 1], [x + tw - 2, y + 10], [x + tw - 2, 104], [x + 1, 104], [x + 1, y + 9]], on ? PAPER : "#a98f5f") + S(t, x + tw / 2 - 1, 84, 17, { align: "c" }); });
  s += slab(X - 4, 100, W + 8, 271, { fill: GROUND, cut: 4, wob: 1.2 }) + box(X, 100, W, 4, PAPER);
  const x = X + 8, y = 111, w = 340, h = 248; s += paper(x, y, w, h, { lip: b }) + ruled(x, y, w, h, a, .8) + rays(x + 12, y + 12, 164, h - 24, x + 94, y + 110, 16, b) + box(x + 12, y + 192, 164, h - 204, a) + model("queen_marigold", x + 12, y + 18, 164, 212);
  const c = x + 188; s += T("MARIGOLD", c + 1.5, y + 21.5, 19, { fill: b, tilt: 0 }) + T("MARIGOLD", c, y + 20, 19, { fill: a, tilt: 0 }) + S("the Stateswoman", c, y + 60, 16, { fill: a }) + S("Rare", c, y + 80, 14, { fill: CLAY }) + box(c, y + 90, w - 204, 1.6, a);
  s += S("She stays with", c, y + 113, 15, { fill: a }) + S("you for ever", c, y + 131, 15, { fill: a }) + S("Epic or better", c, y + 158, 14, { fill: CLAY }) + S("within 3 invites", c, y + 174, 14, { fill: CLAY });
  s += slab(c - 2, y + 184, w - 200, 48, { fill: a, cut: 3, wob: 1 }) + T("INVITE", c + 6, y + 200, 15, { fill: PAPER }) + icon("amber", c + 73, y + 200, 16, "#d58b41", "#8a4a22", PAPER) + T("125", c + 131, y + 200, 15, { fill: PAPER, align: "r" });
  // The chances: a sheet of nine stamps, each with a queen of that rarity.
  [["Common", "42%", "nettle"], ["Uncommon", "29%", "fern"], ["Rare", "18%", "marigold"], ["Epic", "7.3%", "umbra"], ["Legendary", "2.6%", "thorn"], ["Mythic", "0.7%", "aurora"], ["Secret", "0.28%", "tempest"], ["Divine", "0.1%", "solstice"], ["Titan", "0.02%", "primordia"]].forEach(([n, v, q], i) => { const sw = 104, sh = 79, l = x + w + 8 + i % 3 * (sw + 5), t = y + Math.floor(i / 3) * (sh + 5.5), p = PAIR[n];
    s += slab(l, t, sw, sh, { fill: PAPER, cut: 3, wob: .8 }) + rays(l + 5, t + 5, sw - 10, 47, l + sw / 2, t + 32, 12, p[1]) + `<clipPath id="q${i}"><rect x="${l + 5}" y="${t + 5}" width="${sw - 10}" height="47"/></clipPath><g clip-path="url(#q${i})">` + model("queen_" + q, l + 12, t + (i > 6 ? -13 : i > 5 ? -6 : 5), sw - 24, 92) + "</g>" + rule(l + 5, t + 5, sw - 10, sh - 10, p[0], 1.6) + box(l + 5, t + 51, sw - 10, sh - 56, p[0])
      + S(n, l + 9, t + 68, 12, { fill: PAPER }) + S(v, l + sw - 9, t + 68, 13, { fill: PAPER, align: "r" }); });
  return svg(812, 375, s, true); }

function hudDesktop() { reseed(31); let s = strip(700, 16, [150, 220, 150], 66, 28) + goal(24, 66, 400, 96, 1.9);
  s += paper(1512, 16, 384, 248) + ruled(1512, 16, 384, 248, INK, 1) + T("COLONIES", 1536, 38, 24) + S("Sugar", 1872, 60, 18, { align: "r", fill: "#7a5c33" });
  [["KoalaKing", "170M", PAIR.Epic[0]], ["pixelbee", "1.7M", "#c07a24"], ["Maple", "1.28M", CLAY], ["Rowan_22", "170K", PAIR.Rare[0]]].forEach(([n, v, c], i) => { const y = 76 + i * 43, me = i === 2, f = me ? PAPER : INK; if (me) s += slab(1526, y, 356, 40, { fill: INK, cut: 3, wob: 1 });
    s += T(String(i + 1), 1538, y + 11, 18, { fill: f }) + poly([[1572, y + 7], [1596, y + 10], [1590, y + 20], [1597, y + 30], [1572, y + 31]], c) + S(n, 1608, y + 28, 22, { fill: f }) + S(v, 1872, y + 28, 22, { fill: f, align: "r" }); });
  s += paper(24, 876, 330, 186) + ruled(24, 876, 330, 186, INK, 1) + print("sugar", 46, 898, 54, [INK, "#c9a662"]) + T("1.28M", 114, 905, 42) + print("amber", 50, 970, 28, PAIR.Legendary) + S("342", 90, 993, 25) + S("7.3K/20.5K", 332, 993, 22, { align: "r" }) + matches(46, 1008, 286, 32, 18, 7);
  s += roll(376, 966, 82, 96, MENU, { pic: 44, word: 17, keys: ["", "", "", "", "1", "2", "3", ""] });
  [["Wasp Nest", "wasp_nest", "Epic", 1], ["Honeypot", "honeypot_vault", "Epic", 1], ["Granary", "granary", "Rare", 1], ["Toadstool", "toadstool", "Common", 4], ["Mud Kiln", "mud_kiln", "Rare", 2]].forEach(([n, ic, r, c], i) => { const w = 116, x = 1056 + i * 122, y = 920, p = PAIR[r];
    s += paper(x, y, w, 142, { lip: p[1] }) + rule(x + 6, y + 6, w - 12, 130, p[0], 2) + rays(x + 10, y + 10, w - 20, 88, x + w / 2, y + 66, 12, p[1]) + box(x + 10, y + 82, w - 20, 18, p[0]) + model("building_" + ic, x + 12, y + 14, w - 24, 84) + S(n, x + w / 2, y + 124, 18, { align: "c", fill: p[0] })
      + box(x + 6, y + 6, 24, 24, p[0]) + S(String(i + 4), x + 18, y + 25, 18, { fill: PAPER, align: "c" }) + box(x + w - 38, y + 7, 31, 23, PAPER) + S("x" + c, x + w - 11, y + 25, 18, { fill: p[0], align: "r" }); });
  s += paper(1690, 908, 206, 154) + ruled(1690, 908, 206, 154, INK, 1); [["worker", "Workers", "38/45"], ["army", "Soldiers", "11/22"], ["shovel", "Diggers", "4 free"]].forEach(([ic, n, v], i) => { const y = 924 + i * 42; s += print(ic, 1706, y + 3, 26, PAIR.Legendary) + S(n, 1740, y + 24, 19) + S(v, 1880, y + 24, 19, { align: "r", fill: CLAY }); });
  return svg(1920, 1080, s + attack(1636, 806, 260, 84), true); }
export const shots = { c_hud_phone: hudPhone, c_shop_phone: shop, c_prestige_phone: prestige, c_queens_phone: queens, c_hud_desktop: hudDesktop };
