// Direction A, "Tunnel": the loading screen is the interface. Earth hangs from the top, earth lies at the bottom, light between.
// The middle of the screen, from 20% to 80% of its height, stays free. The next thing to do is the only bright thing.
import { C, svg, slab, cutText, textW, say, ant, light, icon, close, poly, ridge, root, reseed, model } from "./kit.mjs";
const RARE = "#4c8291", EPIC = "#8a5583", DIM = "#8f7a66", RAISE = "#33211f", HOT = "#e78f42", SAND = "#c4ab86";
const T = (s, x, y, size, o) => say(s, x, y, size, { face: "Denk One", ...o });
const cut = (s, x, y, h, o) => cutText(s, x, y, h, { tilt: 2, ...o });
// smaller when it would not fit
const fit = (s, x, y, h, w, o) => { const k = Math.min(1, w / textW(s, h)); return cut(s, x, y + h * (1 - k) / 2, h * k, o); };
const hex = (x, y, s, c) => poly([[25,3],[75,3],[98,50],[75,97],[25,97],[2,50]].map(p => [x + p[0] * s / 100, y + p[1] * s / 100]), c) + poly([[40,36],[60,36],[60,64],[40,64]].map(p => [x + p[0] * s / 100, y + p[1] * s / 100]), C.ink);
const three = (x, y, s) => [0, 1, 2].map(q => poly([[x, y + s * (.1 + q * .3)], [x + s, y + s * (.07 + q * .3)], [x + s, y + s * (.25 + q * .3)], [x, y + s * (.28 + q * .3)]], C.light)).join("");
// earth from a flat side to a ragged one, with a thin lit rim
const earth = (x, w, y, to, o, rim = 6) => { const p = ridge(x, w, y, o), d = to < y ? 1 : -1; return poly(close(p.map((q, i) => [q[0], q[1] + d * (rim + (i % 3) * rim * .6)]), to), C.rim) + poly(close(p, to), C.ink); };
const wall = (y, h, x, to, rough, rim) => { const p = ridge(y, h, x, { steps: 9, rough }).map(q => [q[1], q[0]]), d = to > x ? -1 : 1, f = a => a.concat([[to, y + h], [to, y]]); return poly(f(p.map((q, i) => [q[0] + d * (rim + (i % 3) * 2), q[1]])), C.rim) + poly(f(p), C.ink); };
const button = (label, x, y, w, h, size, { hot, off, pic } = {}) => { const iw = pic ? size * 1.5 + 6 : 0, tw = Math.min(textW(label, size), w - iw - 16), x0 = x + (w - tw - iw) / 2, ink = hot ? C.ink : off ? DIM : C.light;
  return slab(x, y, w, h - 5, { fill: hot ? C.light : RAISE, lip: hot ? C.clay : "#4a2a1f", lipH: 5, cut: 6, wob: 1.5 }) + (pic ? pic(x0, y + (h - 5) / 2 - size * .75, size * 1.5) : "") + (label ? fit(label, x0 + iw, y + (h - 5 - size) / 2, size, tw + 1, { fill: ink }) : ""); };
const ghost = `<g opacity=".32">${poly([[12,8],[50,8],[50,40],[12,40]], "#fff")}${poly([[58,8],[96,8],[96,40],[58,40]], "#fff")}<circle cx="84" cy="288" r="52" fill="none" stroke="#fff" stroke-width="3"/><circle cx="84" cy="288" r="22" fill="#fff"/><circle cx="757" cy="322" r="36" fill="none" stroke="#fff" stroke-width="3"/></g>`;
// A hole in the earth with light in it, and one of the game's own models standing on its dark floor.
const den = (x, y, w, h, name, { floor = 10, over = 0, bands = C.glow.slice(1, 6) } = {}) => light(x, y, w, h, x + w / 2, y + h * .5, h * .3, bands, .36) + poly([[x, y + h - floor], [x + w * .45, y + h - floor - 3], [x + w, y + h - floor + 1], [x + w, y + h], [x, y + h]], C.ink) + (name ? model(name, x + 3, y + 3 - over, w - 6, h - floor * .5 - 3 + over) : "");
const tabs = (x, list) => list.map(([t, w], i) => { const s = (i ? "" : slab(x, 312, w - 6, 44, { fill: HOT, cut: 6 })) + T(t, x + (w - 6) / 2, 340, 17, { align: "c", fill: i ? C.light : C.ink }); x += w; return s; }).join("");
const badge = (n, x, y, s) => slab(x, y, s * 1.35, s, { fill: C.rust, cut: 3, wob: 1 }) + cut(n, x + s * .68, y + s * .24, s * .52, { align: "c", tilt: 0 });
// The goal: a slab that fills with light, as the name of the game does while it loads.
const goal = (x, y, w, h, size, part, text, count) => { const m = x + w * part, lip = h * .14; return poly([[x, y - 14], [x + w, y - 14], [x + w - h * .3, y + h], [x + h * .3, y + h + 2]], C.ink) + poly([[x + 8, y], [m, y], [m, y + h - lip], [x + h * .3 + 4, y + h - lip]], C.light) + poly([[x + h * .3 + 1, y + h - lip * 1.6], [m, y + h - lip * 1.6], [m, y + h - lip * .6], [x + h * .3 + 5, y + h - lip * .6]], C.clay) + poly([[m, y], [x + w - 8, y], [x + w - h * .3 - 4, y + h - lip * .6], [m, y + h - lip * .6]], "#6b4a35")
  + `<svg x="0" y="0" width="${m}" height="2000">${reseeded(() => cut(text, x + h * .6, y + (h - lip - size) / 2, size, { fill: C.ink }))}</svg><svg x="${m}" y="0" width="2000" height="2000" viewBox="${m} 0 2000 2000">${reseeded(() => cut(text, x + h * .6, y + (h - lip - size) / 2, size))}</svg>` + cut(count, x + w - h * .6, y + (h - lip - size) / 2, size, { align: "r" }); };
const reseeded = f => { reseed(77); return f(); };

function hudPhone() { reseed(11); let s = "";
  s += goal(290, 52, 326, 28, 14, .5, "Build 4 foragers", "2/4") + earth(0, 812, 49, -10, { steps: 11, rough: 1.5 }, 2);
  s += icon("sugar", 114, 9, 28, C.light, C.clay) + cut("1.28M", 148, 13, 20) + icon("amber", 234, 13, 20, HOT, C.clay, C.light) + cut("342", 260, 16, 15);
  [["Buy", 318, 84], ["My Mound", 406, 142], ["Sell", 552, 84]].forEach(([t, x, w]) => s += button(t, x, 1, w, 45, 17)); // doors in the ceiling
  s += T("Goods", 656, 18, 12, { fill: HOT }) + T("7.3K / 20.5K", 802, 18, 12, { align: "r" }) + poly([[656,25],[802,24],[802,36],[656,37]], "#4a2a1f") + poly([[656,25],[708,24.6],[708,36.6],[656,37]], C.light);
  s += root(272, 48, 26, C.ink) + root(650, 48, 20, C.ink, .3);
  s += wall(44, 228, 746, 822, 3, 4);
  [["shop", "Shop"], ["quests", "Quests"], ["skills", "Skills"], ["prestige", "62%"], ["", "More"]].forEach(([i, t], k) => { const y = 51 + k * 44; s += (i ? icon(i, 766, y + 1, 26) : three(766, y + 1, 26)) + T(t, 779, y + 39, 12, { align: "c", fill: t === "62%" ? HOT : C.light }); });
  s += poly([[748,270],[822,268],[822,288],[764,278]], C.rim) + poly([[748,268],[822,266],[822,283],[766,274]], C.ink) + badge("13", 747, 92, 17);
  const g = [[176,380],[186,322],[230,314],[330,317],[420,312],[560,315],[640,311],[690,319],[700,380]]; s += poly(g.map(q => [q[0], q[1] - 4]), C.rim) + poly(g, C.ink);
  s += ant(420, 309, .1, C.ink, { load: C.rust, step: .3 }) + ant(372, 311, .07, C.ink, { step: .7 }) + ant(346, 312, .07, C.ink, { step: .2 });
  [["stash", "Stash"], ["move", "Move"], ["army", "Army"]].forEach(([i, t], k) => s += icon(i, 202 + k * 52, 322, 30) + T(t, 217 + k * 52, 368, 13, { align: "c" }));
  s += slab(366, 322, 226, 44, { fill: RAISE, lip: C.rust, lipH: 4, cut: 7 }) + icon("army", 380, 328, 30, C.light, C.ink, C.rust) + cut("Attack", 420, 328, 16) + T("Poppy Lab", 420, 359, 13, { fill: SAND });
  s += icon("run", 624, 322, 30) + T("Run", 639, 368, 13, { align: "c" });
  return svg(812, 375, s + ghost, true); }

const X = 44, Y = 10, W = 724, H = 355;
function windowed(sun, top, bottom, title, body, { lit = 1, sub = "" } = {}) {
  let s = `<rect width="812" height="375" fill="${C.ink}" opacity=".62"/>` + slab(X, Y, W, H, { fill: C.ink, lip: C.rim, lipH: 4, cut: 14, wob: 3 }) + light(X + 12, top - 14, W - 24, bottom - top + 28, ...sun);
  s += earth(X + 10, W - 20, top, Y + 30, { steps: 9, rough: 5 }) + earth(X + 10, W - 20, bottom, Y + H - 30, { steps: 9, rough: 3 }) + wall(top - 1, bottom - top + 6, X + 20, X + 6, 4, 4) + wall(top - 1, bottom - top + 6, X + W - 20, X + W - 6, 4, 4);
  return s + cut(title, X + 26, Y + 14, 28, { lip: C.clay, lipH: 4, lit }) + button("", X + W - 60, Y + 5, 46, 46, 10) + icon("close", X + W - 47, Y + 16, 20) + sub + body; }
const purse = x => icon("sugar", x, Y + 14, 24, C.light, C.clay) + cut("1.28M", x + 30, Y + 18, 17) + icon("amber", x + 106, Y + 18, 18, HOT, C.clay, C.light) + cut("342", x + 130, Y + 20, 14);

function shop() { reseed(5); let s = ""; const top = 68, y = 78, h = 200;
  const card = (x, w, col) => { s += [x + 28, x + w - 34].map(q => poly([[q, 60], [q + 5, 60], [q + 4, y + 8], [q + 1, y + 8]], C.ink)).join("") + slab(x, y, w, h, { fill: C.ink, cut: 8, wob: 2 }) + poly([[x + 9, y + 7], [x + w - 10, y + 7], [x + w - 10, y + 14], [x + 9, y + 14]], col); };
  card(76, 256, RARE);
  s += den(88, y + 20, 122, 114, "building_mud_kiln") + fit("Mud Kiln", 220, y + 25, 17, 102) + T("Rare", 220, y + 62, 14, { fill: "#8fc3cf" }) + T("12 workers", 220, y + 83, 14) + T("11.8K a minute", 220, y + 103, 14) + T("2 left", 220, y + 124, 14, { fill: HOT });
  s += button("180K", 88, y + 140, 146, 48, 20, { hot: 1, pic: (a, b, c) => icon("sugar", a, b, c, C.ink, C.clay) }) + button("49", 242, y + 140, 78, 48, 16, { pic: (a, b, c) => hex(a, b, c, C.light) });
  [["building_honeypot_vault", "Honeypot Vault", "Epic", EPIC, "#cf9ac6", "2.4M", "99", 346, 1], ["building_pollen_hive", "Pollen Works", "Rare", RARE, "#8fc3cf", "95K", "49", 542, 0]].forEach(([m, a, r, col, tx, p, rb, x, off]) => { card(x, 184, col);
    s += den(x + 11, y + 20, 162, 84, m, { floor: 8 }) + T(r, x + 12, y + 135, 14, { fill: tx }) + fit(a, x + 12, y + 108, 13, 160);
    s += button(p, x + 10, y + 140, 98, 48, 15, { off, pic: (q, w, e) => icon("sugar", q, w, e, off ? DIM : C.light, C.clay) }) + button(rb, x + 114, y + 140, 60, 48, 14, { pic: (q, w, e) => hex(q, w, e, C.light) }); });
  s += tabs(78, [["Foragers", 114], ["Chambers", 118], ["Barracks", 114], ["Special", 104], ["Decor", 92], ["Passes", 100]]);
  s += ant(670, 303, .085, C.ink, { step: .2 }) + ant(630, 303, .085, C.ink, { step: .5 }) + ant(588, 304, .085, C.ink, { step: .8 });
  return svg(812, 375, windowed([680, 170, 70], top, 302, "Shop", s, { sub: icon("clock", 196, Y + 16, 20, HOT) + T("New stock in 3:04", 222, Y + 33, 15) + purse(484) }), true); }

function prestige() { reseed(23); const top = 74, ground = 232; let s = root(150, 70, 60, C.ink) + root(560, 70, 34, C.ink, .3);
  s += ant(486, 236, .43, C.ink, { load: C.rust, step: .25, turn: -2 }) + ant(96, 231, .11, C.ink) + ant(142, 230, .11, C.ink, { step: .6 });
  s += cut("3.1B", 186, 116, 34, { edge: C.ink, edgeW: 3 }) + cut("of 5B Sugar", 188, 162, 15, { edge: C.ink, edgeW: 3 });
  [["sugar", "+25%", "Sale income"], ["shop", "+50%", "Shop luck"], ["crown", "+56%", "Queen luck"]].forEach(([i, v, t], k) => { const x = 82 + k * 162; s += icon(i, x, 264, 38, C.light, C.clay) + cut(v, x + 50, 264, 24, { fill: HOT }) + T(t, x + 50, 308, 16); });
  s += T("Buildings and Sugar go. Queens, skills and Amber stay.", 82, 342, 14, { fill: SAND }) + button("Not yet", 574, 268, 166, 58, 20, { off: 1 });
  return svg(812, 375, windowed([668, 160, 52], top, ground, "Prestige", s, { lit: .62, sub: T("You start over, but stronger", 280, Y + 35, 17) }), true); }

function queens() { reseed(41); const top = 68, y = 80; let s = model("queen_marigold", 74, 74, 176, 230);
  s += slab(256, y, 176, 198, { fill: C.ink, cut: 8, wob: 2 }) + fit("Marigold", 268, y + 14, 20, 152) + T("the Stateswoman", 268, y + 54, 15) + T("Rare", 268, y + 74, 15, { fill: "#8fc3cf" }) + T("She stays with", 268, y + 97, 14, { fill: SAND }) + T("you for ever", 268, y + 113, 14, { fill: SAND });
  s += button("Invite 125", 264, y + 122, 160, 50, 15, { hot: 1, pic: (a, b, c) => icon("amber", a, b, c, C.ink, C.clay, C.rust) }) + T("Epic or better within 3 invites", 344, y + 189, 12.5, { align: "c", fill: HOT });
  s += slab(440, y, 298, 198, { fill: C.ink, cut: 8, wob: 2 });
  [["Common", "42%"], ["Uncommon", "29%"], ["Rare", "18%"], ["Epic", "7.3%"]].forEach(([n, v], i) => { const x = 484 + i * 71; s += T(n, x, y + 19, 13, { align: "c", fill: SAND }) + T(v, x, y + 36, 15, { align: "c" }); });
  const tile = (x, dy, w, qs, n, v, col) => { const q = (w - 8) / qs.length; s += den(x, y + dy, w, 58, "", { floor: 8 }) + qs.map((m, i) => model("queen_" + m, x + 4 + i * q + (qs[1] ? 18 - i * 36 : 0), y + dy + 2, q, 53)).join("") + poly([[x, y + dy + 58], [x + w, y + dy + 58], [x + w, y + dy + 62], [x, y + dy + 62]], col) + T(n, x + 1, y + dy + 74, 12, { fill: SAND }) + T(v, x + w - 1, y + dy + 74, 12, { align: "r" }); };
  tile(450, 42, 184, ["thorn", "goldie"], "Legendary", "2.6%", "#e78f42"); tile(642, 42, 88, ["aurora"], "Mythic", "0.7%", C.rust);
  tile(450, 120, 88, ["tempest"], "Secret", "0.28%", "#5d6fa8"); tile(546, 120, 88, ["solstice"], "Divine", "0.1%", C.light); tile(642, 120, 88, ["primordia"], "Titan", "0.02%", "#4f8f7a");
  s += tabs(78, [["Invite", 130], ["My Queens", 150], ["Eggs", 120]]) + ant(560, 303, .085, C.ink, { step: .2 }) + ant(610, 303, .085, C.ink, { step: .5 }) + ant(650, 304, .085, C.ink, { step: .8 });
  return svg(812, 375, windowed([160, 176, 74], top, 302, "Queen's Court", s, { sub: icon("amber", 598, Y + 15, 24, HOT, C.clay, C.light) + cut("342", 630, Y + 18, 18) }), true); }

function desktop() { reseed(31); let s = goal(620, 96, 680, 68, 34, .5, "Build 4 foragers", "2/4");
  s += earth(0, 1920, 88, -20, { steps: 15, rough: 5 }, 5);
  s += icon("sugar", 190, 14, 54, C.light, C.clay) + cut("1.28M", 256, 22, 38, { lip: C.clay }) + icon("amber", 440, 26, 34, HOT, C.clay, C.light) + cut("342", 486, 30, 26);
  [["Buy", 652, 170], ["My Mound", 832, 256], ["Sell", 1098, 170]].forEach(([t, x, w]) => s += button(t, x, 6, w, 72, 30));
  s += T("Goods", 1330, 38, 22, { fill: HOT }) + T("7.3K / 20.5K", 1570, 38, 22, { align: "r" }) + poly([[1330,48],[1570,47],[1570,66],[1330,67]], "#4a2a1f") + poly([[1330,48],[1416,47.6],[1416,66.6],[1330,67]], C.light);
  s += root(560, 92, 80, C.ink) + root(600, 92, 44, C.ink) + root(1400, 92, 56, C.ink, .3);
  s += poly([[1604,314],[1930,322],[1930,332],[1610,323]], C.rim) + poly([[1584,60],[1930,60],[1930,322],[1604,314],[1592,200]], C.ink) + T("Richest in the yard", 1616, 58, 24, { fill: HOT });
  [["KoalaKing", "170M"], ["pixelbee", "1.7M"], ["Maple", "1.28M"], ["Rowan_22", "170K"]].forEach(([n, v], i) => { const y = 92 + i * 54, me = i === 2, f = me ? C.ink : C.light; if (me) s += slab(1604, y, 304, 48, { fill: SAND, cut: 7 }); s += cut(String(i + 1), 1620, y + 13, 22, { fill: me ? C.rust : HOT }) + T(n, 1652, y + 33, 25, { fill: f }) + cut(v, 1894, y + 14, 20, { fill: f, align: "r" }); });
  s += wall(362, 516, 1806, 1930, 7, 8);
  [["shop", "Shop"], ["quests", "Quests"], ["skills", "Skills"], ["prestige", "62%"], ["", "More"]].forEach(([i, t], k) => { const y = 378 + k * 100; s += (i ? icon(i, 1834, y, 58) : three(1834, y, 58)) + T(t, 1863, y + 82, 22, { align: "c", fill: t === "62%" ? HOT : C.light }); });
  s += poly([[1804,874],[1930,872],[1930,910],[1836,894]], C.rim) + poly([[1808,870],[1930,868],[1930,900],[1838,886]], C.ink) + badge("13", 1806, 470, 34);
  s += earth(0, 1920, 938, 1100, { steps: 13, rough: 6 }, 6); // the ground, right across
  s += ant(1300, 936, .24, C.ink, { load: C.rust, step: .3 }) + ant(1170, 936, .15, C.ink, { step: .1 }) + ant(1100, 936, .15, C.ink, { step: .6 }) + ant(1030, 936, .15, C.ink, { step: .85 });
  [["Workers", "38/45"], ["Soldiers", "11/22"], ["Diggers", "4 free"]].forEach(([t, v], i) => s += T(t, 40, 988 + i * 34, 24, { fill: SAND }) + T(v, 250, 988 + i * 34, 24, { align: "r" }));
  const key = (n, x) => T(n, x, 978, 18, { fill: DIM });
  [["stash", "Stash"], ["move", "Move"], ["army", "Army"]].forEach(([i, t], k) => { const x = 310 + k * 116; s += key(k + 1, x + 2) + icon(i, x + 24, 962, 64) + T(t, x + 56, 1056, 23, { align: "c" }); });
  s += poly([[668,964],[672,964],[671,1062],[669,1062]], C.rim);
  [["wasp_nest", "Wasp Nest", "x1", EPIC], ["honeypot_vault", "Honeypot", "x1", EPIC], ["granary", "Granary", "x1", RARE], ["toadstool", "Toadstool", "x4", "#7d8a5a"], ["mud_kiln", "Mud Kiln", "x2", RARE]].forEach(([i, t, c, col], k) => { const x = 690 + k * 142; s += slab(x, 952, 132, 116, { fill: RAISE, cut: 8 }) + den(x + 8, 958, 116, 72, "", { floor: 12 }) + poly([[x + 8, 1058], [x + 124, 1058], [x + 124, 1065], [x + 8, 1065]], col) + model("building_" + i, x + 24, 946, 80, 82) + T(k + 4, x + 11, 975, 18, { fill: C.ink }) + slab(x + 96, 1006, 32, 24, { fill: C.ink, cut: 3, wob: 1 }) + T(c, x + 112, 1025, 19, { align: "c", fill: HOT }) + T(t, x + 66, 1050, 21, { align: "c" }); });
  s += slab(1430, 960, 454, 98, { fill: RAISE, lip: C.rust, lipH: 8, cut: 14, wob: 3 }) + icon("army", 1456, 974, 70, C.light, C.ink, C.rust) + cut("Attack", 1550, 976, 36) + T("Poppy Lab", 1550, 1044, 26, { fill: SAND });
  s += `<g opacity=".32">${poly([[16,16],[76,16],[76,72],[16,72]], "#fff")}${poly([[88,16],[148,16],[148,72],[88,72]], "#fff")}</g>`;
  return svg(1920, 1080, s, true); }
export const shots = { a_hud_phone: hudPhone, a_shop_phone: shop, a_prestige_phone: prestige, a_queens_phone: queens, a_hud_desktop: desktop };
