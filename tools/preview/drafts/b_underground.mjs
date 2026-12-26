// UI draft B, "Underground": the screen is a cut through the ground. Places hang from roots at the top, menus are rooms in
// the earth at the bottom, and the middle belongs to the game.
import { C, svg, slab, cutText, textW, say, ant, icon, poly, line, ridge, close, rnd, reseed, light, model } from "./kit.mjs";
const DAY = { ink: C.ink, rim: C.rim, wall: "#be6632", room: "#f2a453", sign: C.light, lip: C.clay, hot: "#c43a1c", ants: C.ink, glow: "#fbd193", deep: "#2a1a1a", goal: C.rust, dark: "#6d2210" };
const NIGHT = { ink: C.night, rim: "#263c38", wall: "#57756a", room: "#96be8c", sign: "#f6ecbe", lip: "#688770", hot: "#c43a1c", ants: C.night, glow: "#d5e0ae", deep: "#1a2725", goal: C.leaf, dark: "#1f4229" };
const rect = (x, y, w, h, f, o = 1) => `<rect x="${x}" y="${y}" width="${w}" height="${h}" fill="${f}" opacity="${o}"/>`;
const at = (pts, x) => { for (let i = 1; i < pts.length; i++) if (x <= pts[i][0]) { const [a, b] = [pts[i - 1], pts[i]]; return a[1] + (b[1] - a[1]) * (x - a[0]) / (b[0] - a[0]); } return pts.at(-1)[1]; };
// Dark earth below a crooked line, with a band of lit soil on it.
const earth = (top, bottom, band, p) => poly(close(top.map(q => [q[0], q[1] - band * 0.4]), bottom), p.rim) + poly(close(top.map(q => [q[0], q[1] + band * 0.6 + rnd() * band * 0.15]), bottom), p.ink);
// A room dug into the earth: a darker wall round a flat lit inside.
function room(x, y, w, h, p, { inside = p.room, wall = p.wall, cut = Math.min(w, h) * 0.17, t = 3 } = {}) {
  return slab(x, y, w, h, { fill: wall, cut, wob: 2 }) + slab(x + t, y + t, w - 2 * t, h - 2 * t, { fill: inside, cut: cut, wob: Math.min(1.2, t * 0.35) });
}
const tunnel = (x, y, w, h, p) => rect(x, y, w, h, p.wall);
const badge = (n, x, y, h, p) => { const w = textW(n, h) + h * 0.9; return slab(x - w, y, w, h * 1.7, { fill: p.hot, cut: 3, wob: 1 }) + cutText(n, x - w / 2, y + h * 0.35, h, { fill: p.sign, align: "c", tilt: 0 }); };
const ghost = (x, y, w, h, t) => `<g opacity=".38">${slab(x, y, w, h, { fill: "#ffffff", cut: 10, wob: 0 })}</g>` + say(t, x + w / 2, y + h / 2 + 4, h > 60 || w < 150 ? 11 : 16, { fill: "#33302f", align: "c" });
const menu = (name, label, x, y, w, h, p, o = {}) => { const size = o.size ?? 12, s = Math.min(w * 0.62, h - size * 1.35 - 9);
  return room(x, y, w, h, p, o) + icon(name, x + (w - s) / 2, y + 6, s, p.ink, o.inside ?? p.room, o.accent ?? p.wall) + say(label, x + w / 2, y + h - size * 0.48, size, { fill: p.ink, align: "c" }); };
// The three places, let down from the top of the screen; k = size. Sell shows how full the colony is.
function places(cx, k, p) { const list = [["BUY", 84], ["MY MOUND", 160], ["SELL", 112]], gap = 6; let x = cx - (84 + 160 + 112 + 2 * gap) * k / 2, s = "";
  for (const [t, w0] of list) { const w = w0 * k; for (const f of [.16, .84]) s += rect(x + w * f - 2.5 * k, 0, 5 * k, 8 * k, p.ink);
    s += slab(x, 4 * k, w, 44 * k, { fill: p.ink, lip: p.rim, lipH: 3 * k, cut: 5 * k, wob: 1.4 * k });
    if (t === "SELL") s += cutText(t, x + w / 2, 9 * k, 16 * k, { fill: p.sign, align: "c", tilt: 1 }) + rect(x + 8 * k, 29 * k, w - 16 * k, 15 * k, p.deep) + rect(x + 8 * k, 29 * k, (w - 16 * k) * .356, 15 * k, p.wall) + say("7.3K/20.5K", x + w / 2, 40.5 * k, 11.5 * k, { align: "c", fill: p.sign });
    else s += cutText(t, x + w / 2, 16 * k, 20 * k, { fill: p.sign, align: "c", tilt: 1 });
    x += w + gap * k; } return s; }
// The one thing to do next, on a leaf; top left corner of a 300 x 38 box.
function goal(x, y, k, p) { const q = (a, b) => [x + a * k, y + b * k]; let s = poly([q(0, 17), q(26, 2), q(150, -1), q(296, 2), q(330, 19), q(300, 35), q(150, 39), q(28, 36)], p.goal) + line([q(326, 19), q(346, 14)], p.ink, 4 * k);
  s += cutText("BUILD 4 FORAGERS", x + 28 * k, y + 11 * k, 15 * k, { fill: C.light, tilt: 1 }); const x0 = 28 * k + textW("BUILD 4 FORAGERS", 15 * k) + 10 * k;
  for (let i = 0; i < 4; i++) s += slab(x + x0 + i * 19 * k, y + 11 * k, 15 * k, 16 * k, { fill: i < 2 ? C.light : p.dark, cut: 2.5 * k, wob: .8 * k }); return s; }

function phone(p, night) {
  reseed(night ? 31 : 11); const W = 812, H = 375, top = ridge(0, W, 315, { steps: 11, rough: 2.5 }); let s = "";
  if (night) s += rect(0, 0, W, H, "#0a1a22", 0.62);
  s += ghost(6, 6, 104, 38, "Roblox") + ghost(20, 186, 112, 112, "thumbstick") + ghost(728, 238, 70, 64, "jump");
  s += places(406, 1, p) + goal(239, 55, 1, p);
  s += earth(top, H, 9, p);
  s += cutText("1.28M", 160, 286, 25, { fill: p.sign, lip: p.lip, edge: p.ink, edgeW: 3 }) + icon("amber", 258, 290, 20, "#e78f42", "#c25a2a", p.sign) + cutText("342", 282, 292, 17, { fill: p.sign, edge: p.ink, edgeW: 3 });
  // attack: a flag at the right edge
  s += rect(800, 150, 6, 86, p.ink) + poly([[800, 152], [676, 156], [688, 177], [677, 200], [800, 199]], p.hot) + cutText("ATTACK", 743, 161, 17, { fill: C.light, align: "c", tilt: 1 }) + say("Poppy Lab", 743, 193, 12, { fill: C.light, align: "c" });
  for (const [x, f] of [[30, 0], [66, .3], [102, .6], [440, .2], [482, .5], [524, .8], [640, .4]]) s += ant(x, at(top, x) - 2, .09, p.ants, { step: f });
  const R = [["shop", "Shop"], ["quests", "Quests"], ["skills", "Skills"], ["prestige", "Prestige"], ["stash", "Build"], ["army", "Army"], ["worker", "More"]], w = 72, g = 7, x0 = 158;
  s += tunnel(x0 + 20, 344, 7 * (w + g) - 60, 9, p) + tunnel(x0 + 4 * (w + g) + 32, 310, 9, 20, p);
  R.forEach(([n, l], i) => { s += menu(n, l, x0 + i * (w + g), 325, w, 48, p, i === 4 ? { inside: p.glow } : {}); });
  s += badge("13", x0 + 2 * w + g + 3, 317, 11, p) + badge("62%", x0 + 4 * w + 3 * g + 3, 317, 11, { ...p, hot: p.ink });
  s += room(728, 325, 76, 48, p, { inside: p.ink }) + icon("run", 737, 338, 21, p.sign) + say("Run", 781, 354, 13, { align: "c", fill: p.sign });
  return svg(W, H, s, true);
}

// A window: the ground has risen. The earth, the title standing on it, the money and the way out.
function risen(title, p, seed, h = 36, amber) { reseed(seed); const top = ridge(0, 812, 54, { steps: 10, rough: 3 }), after = 124 + textW(title, h);
  return rect(0, 0, 812, 375, "#140e12", 0.45) + earth(top, 375, 9, p) + cutText(title, 124, 51 - h, h, { fill: p.sign, lip: p.lip, edge: p.ink, edgeW: 4 }) +
    ghost(6, 6, 104, 34, "Roblox") + [[after + 40, .1], [after + 78, .5]].map(([x, f]) => ant(x, at(top, x) - 2, .1, p.ants, { step: f })).join("") +
    (amber ? icon("amber", 662, 18, 25, "#e78f42", "#c25a2a", p.sign) : icon("sugar", 640, 17, 26, C.light, p.lip)) + cutText(amber ?? "1.28M", amber ? 694 : 672, 20, 21, { fill: p.sign, edge: p.ink, edgeW: 3 }) + slab(758, 4, 46, 44, { fill: p.hot, cut: 5 }) + icon("close", 770, 15, 22, C.light); }
const hexa = (x, y, r, c, hole) => poly([0, 1, 2, 3, 4, 5].map(i => [x + r * Math.sin(i * Math.PI / 3), y - r * Math.cos(i * Math.PI / 3)]), c) + rect(x - r * .3, y - r * .3, r * .6, r * .6, hole);

function shop(p) {
  let s = risen("SHOP", p, 5) + slab(416, 14, 160, 26, { fill: p.ink, cut: 4, wob: 1 }) + say("New stock in 3:04", 496, 32, 14, { align: "c", fill: C.light });
  const tabs = [["pollen", "Foragers"], ["house", "Chambers"], ["nest", "Barracks"], ["crown", "Special"], ["toadstool", "Decor"], ["lock", "Passes"]];
  s += tunnel(119, 84, 10, 262, p);
  tabs.forEach(([n, l], i) => { const y = 64 + i * 51.5, on = i === 0; s += tunnel(106, y + 17, on ? 44 : 16, 11, p) + room(8, y, 102, 46, p, on ? {} : { inside: p.deep, wall: p.rim }) + icon(n, 17, y + 11, 24, on ? p.ink : p.room, on ? p.room : p.deep, p.wall) + say(l, 47, y + 28, 13, { fill: on ? p.ink : C.light }); });
  const cards = [["mud_kiln", "MUD KILN", "Rare", "Needs 12 workers", "11.8K Sugar/min", "180K", "49", "2 left"], ["honeypot_vault", "HONEYPOT VAULT", "Epic", "Makes Honey", "", "2.4M", "99", ""], ["pollen_hive", "POLLEN WORKS", "Rare", "Makes Pollen", "", "95K", "49", ""]];
  const LIT = { Rare: ["#24406b", "#3f7ab8", "#9cc8e4"], Epic: ["#432a60", "#7f4fa8", "#cbaadf"] };
  let x = 146; cards.forEach(([n, name, rar, a, b, price, rb, left], i) => { const w = i ? 196 : 244, [wall, inside, hi] = LIT[rar], y = 66, h = 186, cx = x + w / 2, S = 144, k = w / 244;
    if (i) s += rect(x - 12, 200, 16, 22, p.wall);
    s += room(x, y, w, h, p, { inside, wall, cut: 20, t: 4 }) + poly([[cx - 40 * k, y + 5], [cx + 36 * k, y + 5], [cx + 92 * k, y + h - 26], [cx - 92 * k, y + h - 26]], hi);
    s += poly([[x + 5, y + h - 28], [x + w * .4, y + h - 33], [x + w - 5, y + h - 27], [x + w - 6, y + h - 14], [x + w - 20, y + h - 4], [x + 20, y + h - 4], [x + 6, y + h - 14]], p.ink);
    s += model("building_" + n, cx - S / 2, y + h - 18 - S, S) + (i ? "" : ant(x + 30, y + h - 29, .1, p.ink, { step: .3 }) + ant(x + w - 28, y + h - 28, .1, p.ink, { step: .7, flip: true }));
    s += say(rar, x + 18, y + 24, 14) + (left ? say(left, x + w - 18, y + 24, 14, { align: "r" }) : "");
    if (b) s += say(b, cx, y + h - 11, 13, { align: "c", fill: C.light });
    s += cutText(name, x + 4, 264, i ? 14 : 20, { fill: C.light, tilt: 1.5 }) + say(a, x + 4, 303, 13, { fill: p.room });
    const bw = w - 78; s += slab(x, 314, bw, 46, { fill: C.light, lip: p.lip, lipH: 4 }) + icon("sugar", x + 10, 324, 25, p.ink, p.lip) + cutText(price, x + 42, 327, 19, { fill: p.ink, tilt: 1 });
    s += slab(x + bw + 8, 314, 68, 46, { fill: p.rim, lip: "#4a1d12", lipH: 4 }) + hexa(x + bw + 25, 337, 10, C.light, p.rim) + cutText(rb, x + bw + 40, 329, 16, { fill: C.light, tilt: 1 });
    x += w + 8; });
  return svg(812, 375, s, true);
}

function prestige(p) {
  let s = risen("PRESTIGE", p, 9);
  // the shaft: dug from below, daylight waits above
  const X = 596, Wd = 140, Y0 = 368, Y1 = 60, reach = Y0 - (Y0 - Y1) * 0.62;
  s += rect(X, Y1, Wd, Y0 - Y1, p.deep) + light(X, reach, Wd, Y0 - reach, X + Wd / 2, reach - 10, 40, ["#ab5529", "#be6632", "#d27a3a", "#e78f42", "#f2a453", "#fbd193"], .75);
  s += poly([[X, reach - 5], [X + 32, reach + 6], [X + 66, reach - 2], [X + 104, reach + 9], [X + Wd, reach - 4], [X + Wd, reach - 9], [X, reach - 9]], p.deep);
  const wl = [[X - 6, Y1 + 2]], wr = [[X + Wd + 6, Y1 + 2]]; for (let i = 1; i <= 7; i++) { const y = Y1 + (Y0 - Y1 + 8) * i / 7; wl.push([X + rnd(-2, 7), y]); wr.push([X + Wd - rnd(-2, 7), y]); }
  s += poly([[X - 8, Y1 + 2], ...wl, [X - 8, 375]], p.ink) + poly([[X + Wd + 8, Y1 + 2], ...wr, [X + Wd + 8, 375]], p.ink);
  s += poly([[X + 4, 50], [X + Wd - 2, 49], [X + Wd - 16, 78], [X + 88, 86], [X + 50, 80], [X + 14, 84]], C.light) + say("Daylight", X + Wd / 2, 71, 14, { align: "c", fill: p.ink });
  s += ant(X + Wd - 5, reach + 46, .2, p.ink, { step: .1, turn: -90 }) + ant(X + Wd - 5, reach + 128, .2, p.ink, { step: .5, turn: -90 }) + ant(X + 7, reach + 82, .2, p.ink, { step: .3, turn: 90, flip: true }) + ant(X + 7, reach + 160, .2, p.ink, { step: .8, turn: 90, flip: true });
  s += cutText("62%", X + Wd + 12, reach - 9, 18, { fill: C.light });
  s += cutText("YOU START OVER, BUT STRONGER", 24, 76, 22, { fill: C.light, tilt: 1.5 }) + tunnel(60, 196, 541, 16, p);
  [["sugar", "+25%", "Sale income"], ["shop", "+50%", "Shop luck"], ["crown", "+56%", "Queen luck"]].forEach(([n, v, l], i) => { const x = 24 + i * 184, w = 168; s += room(x, 118, w, 164, p, { cut: 20, t: 5 }) + icon(n, x + w / 2 - 28, 130, 56, p.ink, p.room, p.wall) + cutText(v, x + w / 2, 200, 34, { fill: p.ink, align: "c" }) + say(l, x + w / 2, 264, 16, { fill: p.ink, align: "c" }); });
  s += slab(24, 304, 200, 48, { fill: "#4a3a38", lip: "#2c2022", lipH: 5 }) + cutText("NOT YET", 124, 318, 21, { fill: "#c9b3a6", align: "c", tilt: 1 });
  s += icon("sugar", 246, 314, 30, C.light, p.lip) + cutText("3.1B / 5B", 286, 319, 20, { fill: C.light, tilt: 1 });
  return svg(812, 375, s, true);
}

function desktop(p) {
  reseed(23); const W = 1920, H = 1080, top = ridge(0, W, 938, { steps: 16, rough: 5 }); let s = ghost(16, 12, 200, 52, "Roblox") + places(960, 1.85, p) + goal(660, 104, 1.8, p);
  // leaderboard, on a stone let down on two roots
  s += rect(1600, 0, 8, 24, p.ink) + rect(1860, 0, 8, 24, p.ink) + slab(1560, 14, 346, 180, { fill: p.ink, cut: 10, wob: 2.5 });
  [["KoalaKing", "170M"], ["pixelbee", "1.7M"], ["Maple", "1.28M"], ["Rowan_22", "170K"]].forEach(([n, v], i) => { const y = 24 + i * 40, me = i === 2; if (me) s += slab(1569, y, 328, 39, { fill: p.room, cut: 5, wob: 1 }); const f = me ? p.ink : C.light; s += cutText(String(i + 1), 1583, y + 10, 19, { fill: me ? p.ink : p.wall, tilt: 1 }) + say(n, 1614, y + 28, 23, { fill: f }) + cutText(v, 1884, y + 10, 19, { fill: f, align: "r", tilt: 1 }); });
  s += earth(top, H, 18, p);
  s += cutText("1.28M", 34, 872, 62, { fill: p.sign, lip: p.lip, edge: p.ink, edgeW: 6 }) + icon("amber", 326, 884, 44, "#e78f42", "#c25a2a", p.sign) + cutText("342", 382, 888, 36, { fill: p.sign, edge: p.ink, edgeW: 5 });
  // attack: a flag on the surface
  s += rect(1398, 846, 11, 100, p.ink) + poly([[1409, 848], [1654, 852], [1634, 886], [1652, 926], [1409, 924]], p.hot) + cutText("ATTACK", 1520, 859, 32, { align: "c", tilt: 1 }) + say("Poppy Lab", 1520, 915, 22, { align: "c" });
  s += slab(1690, 794, 214, 130, { fill: p.ink, cut: 8 });
  [["worker", "Workers", "38/45"], ["army", "Soldiers", "11/22"], ["shovel", "Diggers", "4 free"]].forEach(([n, l, v], i) => { const y = 804 + i * 39; s += icon(n, 1704, y + 2, 29, C.light, p.ink, p.room) + say(l, 1744, y + 25, 21) + say(v, 1892, y + 25, 21, { fill: p.room, align: "r" }); });
  s += ant(620, at(top, 620) - 4, .3, p.ants, { step: .25, load: C.rust }); for (const [x, f] of [[760, .1], [830, .5], [900, .3], [1200, .7], [1270, .1]]) s += ant(x, at(top, x) - 4, .15, p.ants, { step: f });
  // rooms: menus | building | what can be placed
  let x = 22; const y = 968, h = 104; s += tunnel(60, 1010, 1800, 18, p) + tunnel(790, 932, 18, 50, p) + tunnel(1560, 932, 18, 50, p);
  [["shop", "Shop"], ["quests", "Quests"], ["skills", "Skills"], ["prestige", "Prestige 62%"], ["worker", "More"]].forEach(([n, l], i) => { const w = i === 3 ? 144 : 110; s += menu(n, l, x, y, w, h, p, { size: 20, t: 5 }); if (i === 1) s += badge("13", x + w + 6, y - 12, 19, p); x += w + 10; });
  x += 30; ["stash Stash", "move Move", "army Army"].forEach(q => { const [n, l] = q.split(" "); s += menu(n, l, x, y, 112, h, p, { size: 20, t: 5, inside: p.glow }); x += 122; }); x += 30;
  [["wasp_nest", "Wasp Nest", 1], ["honeypot_vault", "Honeypot", 1], ["granary", "Granary", 1], ["toadstool", "Toadstool", 4], ["pollen_hive", "Pollen", 2], ["mud_kiln", "Mud Kiln", 1]].forEach(([n, l, c], i) => { s += room(x, y, 124, h, p, { inside: p.deep, t: 4 }) + poly([[x + 44, y + 5], [x + 80, y + 5], [x + 104, y + 74], [x + 20, y + 74]], p.wall) + model("building_" + n, x + 25, y + 4, 74) + say(l, x + 62, y + 93, 19, { align: "c" }) + say("x" + c, x + 114, y + 28, 19, { align: "r", fill: p.room }) + say(String(i + 1), x + 12, y + 28, 19, { fill: p.room }); x += 134; });
  return svg(W, H, s, true);
}
// The Queen's Court: her chamber on the left, and the deeper the layer of earth, the rarer the queens that sleep in it.
function queens(p) {
  let s = risen("QUEEN'S COURT", p, 14, 30, "342") + tunnel(119, 84, 10, 262, p);
  [["crown", "Invite"], ["worker", "My Queens"], ["stash", "Eggs"]].forEach(([n, l], i) => { const y = 66 + i * 64, on = !i; s += tunnel(106, y + 21, on ? 44 : 16, 11, p) + room(8, y, 102, 54, p, on ? {} : { inside: p.deep, wall: p.rim }) + (i === 2 ? poly([[24, y + 15], [31, y + 15], [39, y + 28], [38, y + 36], [32, y + 41], [23, y + 41], [17, y + 36], [16, y + 28]], p.room) : icon(n, 15, y + 16, 22, on ? p.ink : p.room, on ? p.room : p.deep, p.wall)) + say(l, i === 1 ? 40 : 45, y + 32, i === 1 ? 12.5 : 13, { fill: on ? p.ink : C.light }); });
  const x = 146, y = 66, w = 326, h = 218, cx = x + w / 2;
  s += room(x, y, w, h, p, { inside: "#3f7ab8", wall: "#24406b", cut: 22, t: 5 }) + poly([[cx - 60, y + 6], [cx + 52, y + 6], [cx + 122, y + h - 44], [cx - 122, y + h - 44]], "#9cc8e4");
  s += poly([[x + 6, y + h - 46], [x + 120, y + h - 52], [x + 230, y + h - 48], [x + w - 7, y + h - 53], [x + w - 7, y + h - 24], [x + w - 27, y + h - 5], [x + 26, y + h - 5], [x + 7, y + h - 24]], p.ink);
  s += model("queen_marigold", cx - 86, y + 9, 172, 170) + say("Rare", x + 20, y + 27, 15) + ant(x + 38, y + h - 49, .12, p.ink, { step: .3 }) + ant(x + w - 36, y + h - 51, .12, p.ink, { step: .7, flip: true });
  s += cutText("MARIGOLD", x + 16, y + h - 35, 17, { tilt: 1 }) + say("the Stateswoman", x + w - 18, y + h - 20, 15, { fill: p.room, align: "r" });
  s += slab(146, 300, 176, 52, { fill: C.light, lip: p.lip, lipH: 5 }) + cutText("INVITE", 158, 319, 16, { fill: p.ink, tilt: 1 }) + icon("amber", 233, 315, 23, "#e78f42", "#c25a2a", p.ink) + cutText("125", 266, 317, 19, { fill: p.ink, tilt: 1 });
  s += say("Epic or better", 334, 314, 14) + say("within 3 invites", 334, 331, 14) + say("She stays with you", 334, 352, 12, { fill: p.room }) + say("for ever", 334, 366, 12, { fill: p.room });
  const L = [["Common", "42%", "#5d5654"], ["Uncommon", "29%", "#3b6a36"], ["Rare", "18%", "#2f639c"], ["Epic", "7.3%", "#6f439a"], ["Legendary", "2.6%", "#a8621a", ["thorn", .3], ["goldie", .36]], ["Mythic", "0.7%", "#a8304a", ["aurora", .36]], ["Secret", "0.28%", "#3a3a4c", ["tempest", .26]], ["Divine", "0.1%", "#8a6a1c", ["solstice", .32, 7]], ["Titan", "0.02%", "#17695f", ["primordia", .36, 6]]];
  let ly = 64; const X = 490, W = 314; for (const [n, v, c, ...qs] of L) { const H = qs.length ? 38 : 26, sag = rnd(-2, 2);
    s += poly([[X + rnd(0, 4), ly], [X + 100, ly + sag], [X + 220, ly - sag], [X + W - rnd(0, 4), ly], [X + W - rnd(0, 4), ly + H - 3], [X + 200, ly + H - 3 + sag], [X + 90, ly + H - 3 - sag], [X + rnd(0, 4), ly + H - 3]], c);
    s += say(n, X + 14, ly + H / 2 + 4, 15) + cutText(v, X + W - 14, ly + H / 2 - 8, 13, { align: "r", tilt: 1 });
    qs.forEach(([q, f, up = 0], i) => { const bx = X + 112 + i * 56 + (qs.length === 1 ? 28 : 0), id = "q" + q; s += `<clipPath id="${id}"><rect x="${bx}" y="${ly + 1}" width="52" height="${H - 5}"/></clipPath><g clip-path="url(#${id})">${rect(bx, ly, 52, H, C.light, .22)}${model("queen_" + q, bx + 26 - 82 * f, ly + 17 - 37 - up, 82, 98, 'style="overflow:visible"')}</g>`; });
    ly += H; }
  return svg(812, 375, s, true);
}
export const shots = { b_hud_phone: () => phone(DAY), b_hud_phone_night: () => phone(NIGHT, true), b_shop_phone: () => shop(DAY), b_prestige_phone: () => prestige(DAY), b_queens_phone: () => queens(DAY), b_hud_desktop: () => desktop(DAY) };
