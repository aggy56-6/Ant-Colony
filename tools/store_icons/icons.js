// One entry per picture: background, camera and subject. `dir` is where the camera stands.
import * as T from "three";
import { G, at, size, ball, box, cyl, ring, lathe, tube, extrude, crumb, sugar, gem, ant, antHead, face, mesh, newId, rng, INK, mound, flag, crown, moon, star, sprout, blade, bulb } from "./kit.js";
export const BG = { pass: "#ffc531", pack: "#4fc04a", sugar: "#ff86b8", amber: "#ff8f2b", clock: "#3f9df0", shelf: "#1fb5a6", frame: "#454aa8", secret: "#57c84d",
  veryeasy: "#57c84d", easy: "#3f9df0", medium: "#9a5be6", hard: "#ff8a24", veryhard: "#dc2f33" };
const COOKIE = ["#eeb566", "#e2a14f", "#f6c67d"];

function basket() {
  const g = G(), id = newId();
  g.add(lathe([[0.05, 0], [1.15, 0], [1.28, 0.1], [1.72, 1.55], [1.6, 1.55], [1.2, 0.2]], "#a9642b", { id, rough: 0.8 }));
  for (const y of [0.16, 0.56, 0.96]) g.add(at(ring(1.27 + (y - 0.1) * 0.303, 0.13, y === 0.56 ? "#c98343" : "#b87235", { rough: 0.8 }), 0, y, 0, Math.PI / 2));
  g.add(at(ring(1.7, 0.21, "#e8413c", { rough: 0.7 }), 0, 1.52, 0, Math.PI / 2));
  for (let i = 0; i < 16; i += 2) { const a = (i / 16) * Math.PI * 2 + 0.2;
    g.add(at(size(ball(0.225, "#fff4e4", { rough: 0.8 }), 1.25, 1.02, 1.02), Math.cos(a) * 1.7, 1.52, Math.sin(a) * 1.7, 0, -a + Math.PI / 2)); }
  g.add(tube([[-1.72, 1.5, 0], [-1.62, 2.7, 0], [-0.95, 3.55, 0], [0, 3.85, 0], [0.95, 3.55, 0], [1.62, 2.7, 0], [1.72, 1.5, 0]], 0.17, "#8a4b1e", { rough: 0.8 }));
  const c = [[-0.95, 1.8, 0.55, 0.62], [0.05, 1.8, 0.95, 0.66], [1.0, 1.8, 0.5, 0.6], [-0.55, 2.35, -0.1, 0.7], [0.55, 2.4, 0.1, 0.7], [0, 1.7, -0.8, 0.8], [0.02, 2.92, 0.05, 0.5]];
  c.forEach(([x, y, z, r], i) => g.add(at(crumb(r, COOKIE[i % 3], i + 3, i === 5 ? 0 : 3), x, y, z)));
  return g;
}

// Chest that opens towards the viewer. w, h, d in units.
function chest(body, dark, band, w = 3.4, h = 1.5, d = 2.1) {
  const g = G(), wall = 0.18, id = newId();
  g.add(at(box(w, h, wall, body, { id }), 0, h / 2, d / 2), at(box(w, h, wall, dark, { id }), 0, h / 2, -d / 2));
  for (const s of [-1, 1]) g.add(at(box(wall, h, d, body, { id }), s * (w / 2 - wall / 2), h / 2, 0));
  g.add(at(box(w, 0.12, d, dark, { id }), 0, 0.06, 0));
  g.add(at(box(w + 0.14, 0.26, 0.3, band), 0, h - 0.06, d / 2), at(box(w + 0.14, 0.24, 0.3, band), 0, 0.12, d / 2));
  for (const s of [-1, 1]) g.add(at(box(0.32, h + 0.06, 0.3, band), s * (w / 2 - 0.1), h / 2, d / 2), at(box(0.24, 0.26, d + 0.1, band), s * (w / 2 - 0.05), h - 0.06, 0));
  g.add(at(box(0.62, 0.68, 0.24, "#fff1c4"), 0, h - 0.24, d / 2 + 0.16), at(ball(0.1, INK), 0, h - 0.18, d / 2 + 0.28), at(box(0.09, 0.24, 0.1, INK), 0, h - 0.33, d / 2 + 0.27));
  // Lid: half a barrel, tipped back; we see its inside.
  const lid = G(), r = d / 2, lidId = newId();
  const half = (rad, len, c, o) => { const m = mesh(new T.CylinderGeometry(rad, rad, len, 40, 1, false, 0, Math.PI), c, { two: true, ...o }); m.rotation.z = Math.PI / 2; return m; };
  const arc = (rad, y0) => Array.from({ length: 21 }, (_, i) => { const a = Math.PI * i / 20; return [Math.cos(a) * rad, Math.sin(a) * rad * 0.8]; });
  const shell = (len, r1, r2, c, o) => { const pts = [...arc(r1), ...arc(r2).reverse()]; const m = extrude(pts, len, c, { bevel: 0.03, ...o }); m.rotation.y = Math.PI / 2; return m; };
  lid.add(shell(w - 0.1, r, r - 0.2, body, { id: lidId }));
  for (const s of [-1, 1]) lid.add(at(shell(0.3, r + 0.08, r - 0.24, band), s * (w / 2 - 0.12), 0, 0, 0, Math.PI / 2));
  for (const s of [-1, 1]) { const cap = extrude(arc(r - 0.1), 0.1, dark, { bevel: 0 }); lid.add(at(cap, s * (w / 2 - 0.2), 0, 0, 0, Math.PI / 2)); }
  g.add(at(G(at(lid, 0, 0, r)), 0, h, -d / 2, -1.75));
  return g;
}

function bee() {
  const g = G();
  g.add(size(ball(0.8, "#ffc61f"), 1.05, 1, 1));
  const f = face(); g.add(at(size(f, 0.8), 0, 0, 0));
  g.add(at(size(ring(0.62, 0.2, "#33201a"), 1, 1, 1), 0, 0.02, -0.42));
  for (const s of [-1, 1]) {
    g.add(at(size(ball(0.62, "#dff4ff", { rough: 0.25 }), 0.62, 1, 0.16), s * 0.98, 0.72, -0.45, 0, 0, -s * 0.75));
    g.add(tube([[s * 0.25, 0.7, 0.2], [s * 0.34, 1.02, 0.28], [s * 0.58, 1.16, 0.36]], 0.075, "#33201a"), at(ball(0.13, "#33201a"), s * 0.6, 1.17, 0.37));
  }
  return g;
}

const cubes = (g, list, s = 1) => { for (const [x, y, z, ry = 0, k = 1, rz = 0] of list) g.add(at(sugar(s * k), x, y, z, 0, ry, rz)); return g; };
// Heap of loose sugar: a soft cone with grains.
function heap(r, h, seed = 5, grains = 26) {
  const rnd = rng(seed * 997), id = newId();
  const g = G(lathe([[0, h], [r * 0.12, h * 0.97], [r * 0.35, h * 0.72], [r * 0.62, h * 0.38], [r * 0.86, h * 0.12], [r, 0], [0, 0]], "#ffffff", { id, rough: 0.9 }));
  for (let i = 0; i < grains; i++) { const a = rnd() * 6.28, k = 0.25 + rnd() * 0.7; g.add(at(box(0.16, 0.16, 0.16, "#dcecff", { r: 0.02, id }), Math.cos(a) * r * k, h * (1 - k) ** 1.15 + 0.05, Math.sin(a) * r * k, rnd(), rnd(), rnd())); }
  return g;
}
const coin = (r, id) => G(at(cyl(r, r, r * 0.26, "#ffc21f", { rough: 0.3, id }), 0, 0, 0, Math.PI / 2), at(ring(r * 0.8, r * 0.07, "#ffdf6e"), 0, 0, r * 0.14), at(extrude(Array.from({ length: 10 }, (_, i) => { const a = i * Math.PI / 5 + Math.PI / 2, q = r * (i % 2 ? 0.24 : 0.5); return [Math.cos(a) * q, Math.sin(a) * q]; }), r * 0.1, "#e8890c", { bevel: r * 0.04 }), 0, 0, r * 0.15));
const shovel = () => { const g = G(), id = newId();
  g.add(at(cyl(0.15, 0.15, 3.4, "#b06a30"), 0, 0.9, 0), at(cyl(0.19, 0.19, 1.25, "#e8413c"), 0, 2.65, 0, 0, 0, Math.PI / 2), at(cyl(0.24, 0.26, 0.6, "#8f9aaa"), 0, -0.75, 0));
  const pts = [[-0.8, 0.75], [0.8, 0.75], [0.88, 0.3], [0.84, -0.3], [0.6, -0.85], [0, -1.35], [-0.6, -0.85], [-0.84, -0.3], [-0.88, 0.3]];
  g.add(at(extrude(pts, 0.16, "#dbe4ee", { id, rough: 0.3 }), 0, -1.75, 0), at(box(0.14, 1.3, 0.12, "#aab6c4"), 0, -1.55, 0.14)); return g; };
const pollen = (r, s) => { const g = G(ball(r, "#ffd62e", { rough: 0.9 })), rnd = rng(s * 91 + 7); for (let i = 0; i < 9; i++) { const a = rnd() * 2.6 - 1.3, b = rnd() * 2.2 - 0.9; g.add(at(ball(r * 0.17, "#ff9d1c"), Math.sin(a) * Math.cos(b) * r * 0.97, Math.sin(b) * r * 0.97, Math.cos(a) * Math.cos(b) * r * 0.97)); } return g; };
const daisy = r => { const g = G(); for (let i = 0; i < 8; i++) { const a = i * Math.PI / 4; g.add(at(size(ball(r * 0.42, "#ffffff"), 1.25, 0.72, 0.35), Math.cos(a) * r * 0.68, Math.sin(a) * r * 0.68, 0, 0, 0, a)); } g.add(at(size(ball(r * 0.42, "#ffc21f"), 1, 1, 0.6), 0, 0, 0.1)); return g; };
const eyes = (r, x, y, z, o = {}) => { const g = G(); for (const s of [-1, 1]) g.add(at(size(ball(r, "#ffffff"), 0.85, 1.1, 0.5), s * x, y, z, 0, s * 0.35), at(size(ball(r * 0.6, "#1c1210"), 0.9, 1.1, 0.5), s * (x - r * 0.08), y - r * 0.05, z + r * 0.42, 0, s * 0.3), at(ball(r * 0.18, "#fff", { glow: 0.6 }), s * (x - r * 0.08) - r * 0.15, y + r * 0.25, z + r * 0.75), ...(o.brow ? [at(box(r * 1.7, r * 0.42, r * 0.5, o.brow), s * x, y + r * 0.95, z + r * 0.2, 0, s * 0.3, s * 0.42)] : [])); return g; };

export const icons = {
  auto_collect: { set: "robux", bg: "pass", dir: [0, 0.42, 1], make: basket },
  pack_mega: { set: "robux", bg: "pack", dir: [0.38, 0.42, 1], make() {
    const g = chest("#8b45d6", "#5b2a96", "#ffc02b", 3.9, 1.6, 2.3);
    g.add(at(size(bee(), 1.2), 0, 2.6, -0.15, 0, 0.3));
    g.add(at(gem(0.62), 1.2, 1.95, 0.3, 0.25, 0.3, -0.3), at(sugar(0.8), -1.25, 1.75, 0.35, 0.3, 0.5, 0.2), at(sugar(0.62), -0.62, 1.72, 0.72, 0.1, 0.2, -0.35), at(gem(0.42), 0.55, 1.85, 0.75, 0.3, 0.1, 0.3));
    g.add(at(box(3.4, 0.8, 1.8, "#ffd95a"), 0, 1.0, 0));
    return g;
  } },
  first_forager: { set: "badges", bg: "veryeasy", dir: [0, 0.3, 1], make() {
    const g = G();
    const c = [[-1.75, 0.55, 0.3, 0.72], [-0.6, 0.6, 0.9, 0.82], [0.7, 0.58, 0.9, 0.78], [1.8, 0.5, 0.3, 0.68], [-1.05, 1.35, 0.1, 0.78], [0.1, 1.5, 0.25, 0.86], [1.1, 1.3, 0.05, 0.74], [0, 0.8, -0.6, 1.1]];
    c.forEach(([x, y, z, r], i) => g.add(at(crumb(r, COOKIE[i % 3], i + 21, i === 7 ? 0 : 3), x, y, z)));
    g.add(at(size(ant(), 0.86), 0.1, 2.2, 0.35, 0, -0.3));
    return g;
  } },
  picnic: { set: "badges", bg: "veryhard", dir: [0, 0.22, 1], make() {
    const g = G(), s = G();
    const slab = (y, h, c, w, d, o) => at(box(w, h, d, c, o), 0, y, 0);
    s.add(slab(0.24, 0.5, "#f4cf8e", 4.2, 2, { r: 0.2, rough: 0.8 }));
    const wave = Array.from({ length: 27 }, (_, i) => [-2.35 + i * 4.7 / 26, 0.66 + Math.sin(i * 1.45) * 0.1, 1.02]);
    s.add(slab(0.62, 0.2, "#4db53c", 4.4, 2.1), tube(wave, 0.15, "#66cf48"));
    s.add(slab(0.87, 0.24, "#ffcf33", 4.25, 2.1, { r: 0.05 }));
    for (const x of [-1.35, 0, 1.35]) s.add(at(cyl(0.66, 0.66, 0.3, "#e5352f"), x, 1.12, 0.55));
    s.add(slab(1.55, 0.6, "#f4cf8e", 4.2, 2, { r: 0.24, rough: 0.8 }));
    s.add(slab(1.8, 0.2, "#c9813a", 4.24, 2.04, { r: 0.1, rough: 0.8 }));
    s.add(at(cyl(0.06, 0.06, 1.3, "#f7e3b4"), 0, 2.4, 0), at(size(ball(0.42, "#7fbf3a"), 1.2, 1, 1), 0, 2.75, 0), at(ball(0.17, "#e5352f"), 0.44, 2.75, 0.14));
    g.add(at(size(s, 1.18, 1.25, 1), 0, 2.75, -0.3, 0, -0.12, 0.05));
    for (const x of [-1.5, 1.7]) g.add(at(size(ant("#ffb03a", "#7a3210"), 0.9), x, 0, 0.35, 0, -0.35));
    return g;
  } },

  swift: { set: "robux", bg: "pass", dir: [0.35, 0.3, 1], make() {
    const g = G(), a = [[-0.95, 1.7], [-0.05, 1.7], [1.15, 0], [-0.05, -1.7], [-0.95, -1.7], [0.25, 0]];
    for (const x of [-0.85, 0.85]) g.add(at(extrude(a, 0.7, "#ffdd3c", { bevel: 0.12, rough: 0.3 }), x));
    return g;
  } },
  auto_sell: { set: "robux", bg: "pass", dir: [0, 0.3, 1], make() {
    const g = G(), id = newId();
    g.add(size(lathe([[0, -1.5], [0.9, -1.42], [1.55, -1], [1.8, -0.3], [1.62, 0.45], [1.25, 1], [1.12, 1.25], [0, 1.25]], "#c8397a", { id, rough: 0.7 }), 1.1, 1, 0.8));
    g.add(at(size(ring(1.17, 0.17, "#ffd04a", { rough: 0.3 }), 1.1, 0.8, 1), 0, 1.25, 0, Math.PI / 2));
    g.add(at(size(coin(0.72), 1), -0.62, 1.85, 0, -0.1, 0.25, 0.25), at(coin(0.72), 0.62, 1.8, 0.1, -0.1, -0.25, -0.25), at(coin(0.8), 0, 2.1, 0.35, -0.1));
    g.add(at(ball(0.27, "#ffd04a", { rough: 0.3 }), -0.2, 1.22, 1.05), at(ball(0.27, "#ffd04a", { rough: 0.3 }), 0.2, 1.42, 1.02));
    g.add(at(coin(0.55), 1.7, -1.05, 1.0, -0.2, -0.2), at(coin(0.55), -1.75, -1.1, 0.9, -0.2, 0.3));
    return g;
  } },
  custom_colony: { set: "robux", bg: "pass", dir: [0, 0.18, 1], make() {
    const g = G(at(flag("#e8312f", { h: 4.6, w: 4.4, t: 3, pole: "#7a3f18" }), -1.9, 0.4, 0)), c = "#fff4e4", id = newId(), e = G();
    // An ant from above, printed on the cloth.
    for (const [x, rx, ry] of [[-0.95, 0.62, 0.42], [0, 0.36, 0.27], [0.7, 0.42, 0.38]]) e.add(at(size(ball(1, c, { id }), rx, ry, 0.12), x, 0, 0));
    for (const s of [-1, 1]) { for (const i of [-1, 0, 1]) e.add(tube([[i * 0.16, 0, 0], [i * 0.42, s * 0.55, 0], [i * 0.78 - 0.05, s * 0.98, 0]], 0.085, c, { id })); e.add(tube([[0.9, s * 0.15, 0], [1.25, s * 0.35, 0], [1.55, s * 0.3, 0]], 0.08, c, { id })); }
    g.add(at(e, 0.25, 3.35, 0.42, 0, 0, 0.12), at(size(mound({ door: false, steps: 3 }), 1.25, 0.55, 1), -1.9, -0.2, 0));
    return g;
  } },
  night_shift: { set: "robux", bg: "pass", dir: [0, 0.25, 1], make() {
    const g = G(size(mound(), 1.9, 1.5, 1.6));
    g.add(at(moon("#c9b8ff", 1.3), 0.15, 3.95, 0, 0, 0, 0.45));
    g.add(at(star(0.42), -1.75, 3.1, 0, 0, 0, 0.2), at(star(0.34), 0.75, 4.45, 0), at(star(0.3), 1.95, 2.9, 0, 0, 0, 0.3));
    return g;
  } },
  double_workers: { set: "robux", bg: "pass", dir: [0, 0.45, 1], make() {
    const g = G(), egg = (x, y, z, r, rz, c) => { const o = size(ball(1, c, { rough: 0.35 }), r * 0.8, r * 1.08, r * 0.8); return at(o, x, y, z, 0, 0, rz); };
    g.add(egg(-0.95, 1.25, 0.1, 1.15, 0.28, "#fff1dc"), egg(0.98, 1.25, 0.1, 1.15, -0.28, "#fff1dc"), egg(0, 1.75, -0.5, 1.3, 0, "#fffaf0"), egg(0.02, 0.95, 1.0, 1.02, 0.05, "#fffaf0"));
    const rnd = rng(77);
    for (let i = 0; i < 3; i++) g.add(at(size(ring(1.95 + i * 0.1, 0.3, i % 2 ? "#7c4320" : "#96552a", { rough: 0.9 }), 1, 0.85, 1), 0, 0.1 + i * 0.32, 0, Math.PI / 2));
    g.add(at(cyl(1.9, 1.8, 0.4, "#5f3116"), 0, 0, 0));
    return g;
  } },
  fast_dig: { set: "robux", bg: "pass", dir: [0.2, 0.25, 1], make() {
    const g = G(at(shovel(), 0, 1.6, 0, 0, 0, -0.6));
    const rnd = rng(5); for (const [x, y, z, r] of [[-1.9, -1.35, 0.3, 0.7], [-0.9, -1.45, 0.7, 0.8], [0.15, -1.45, 0.3, 0.62], [-2.7, -1.5, 0.5, 0.42], [-1.2, -1.1, -0.5, 0.8]]) g.add(at(crumb(r, "#8f5227", Math.floor(rnd() * 90) + 1, 0), x, y, z));
    for (const [x, y, r] of [[1.1, -0.35, 0.24], [0.75, 0.35, 0.18], [-2.3, 0.1, 0.22]]) g.add(at(crumb(r, "#8f5227", 8, 0), x, y, 0.4));
    return g;
  } },
  fast_mind: { set: "robux", bg: "pass", dir: [0, 0.12, 1], make() {
    const g = G(bulb({ color: "#fff6c4" }));
    g.add(tube([[-0.3, 0.3, 1.0], [-0.42, 1.15, 1.32], [-0.2, 1.45, 1.36], [0, 1.1, 1.36], [0.2, 1.45, 1.36], [0.42, 1.15, 1.32], [0.3, 0.3, 1.0]], 0.075, "#ff8a1c"));
    for (let i = 0; i < 7; i++) { const a = -0.42 + i * (Math.PI + 0.84) / 6; g.add(at(box(0.7, 0.24, 0.24, "#ffffff", { glow: 0.4 }), Math.cos(a) * 2.05, 1.45 + Math.sin(a) * 2.05, 0, 0, 0, a)); }
    return g;
  } },
  double_speed: { set: "robux", bg: "pass", dir: [0, 0.22, 1], make() {
    const g = G(at(ant("#f5742b", "#8a3a12", { run: true }), 0, 0, 0, 0, -0.35, 0.1));
    for (const [y, l, x] of [[3.1, 1.5, -1.5], [2.45, 1.0, -2.75], [0.95, 1.0, -2.85], [0.3, 1.3, -2.4]]) g.add(at(box(l, 0.24, 0.24, "#ffffff", { glow: 0.3 }), x, y, 0));
    return g;
  } },
  double_sugar: { set: "robux", bg: "pass", dir: [0.55, 0.55, 1], make() { return cubes(G(), [[-1.02, 0, 0, 0.12], [0.85, 0.02, 0.35, -0.12, 1.0], ], 1.85); } },
  extra_queen: { set: "robux", bg: "pass", dir: [0, 0.32, 1], make() { return size(crown({ points: 7, lining: "#d62f4b", color: "#ffd93b", gems: ["#e8413c", "#3f9df0"] }), 1, 1.2, 1); } },
  pack_starter: { set: "robux", bg: "pack", radius: 192, dir: [0.38, 0.42, 1], make() {
    const g = chest("#d93a35", "#8f1f22", "#ffc02b", 3.0, 1.5, 2.1);
    g.add(at(size(antHead("#a8481f", "#5e210c"), 0.78), 0.25, 2.1, 0, 0, 0.3), at(sugar(0.75), -0.9, 1.62, 0.4, 0.2, 0.5, 0.15), at(gem(0.42), 1.02, 1.65, 0.5, 0.3, 0.2, -0.2), at(box(2.6, 0.7, 1.6, "#ffd95a"), 0, 1.0, 0));
    return g;
  } },
  pack_forager: { set: "robux", bg: "pack", dir: [0.38, 0.42, 1], make() {
    const g = chest("#1f8a4c", "#0f5530", "#ffe9b0", 3.4, 1.5, 2.1);
    g.add(at(pollen(0.72, 1), -0.85, 1.75, 0.2), at(pollen(0.62, 2), 0.95, 1.7, 0.45), at(pollen(0.55, 3), 0.1, 1.65, 0.6), at(daisy(1.0), 0.15, 2.65, -0.15, -0.15, 0.3), at(box(3, 0.7, 1.6, "#ffd62e"), 0, 1.0, 0));
    return g;
  } },
  pack_digger: { set: "robux", bg: "pack", dir: [0.38, 0.42, 1], make() {
    const g = chest("#9a5a2a", "#5f3314", "#c3cedb", 3.4, 1.5, 2.1), clay = (x, y, z, ry, rz = 0) => at(box(1.05, 0.55, 0.65, "#e07a4a", { rough: 0.9 }), x, y, z, 0, ry, rz);
    g.add(at(size(shovel(), 0.72), 0.95, 2.35, 0.0, -0.1, 0.3, Math.PI - 0.35), clay(-0.85, 1.65, 0.45, 0.2), clay(-0.35, 1.75, -0.2, -0.2), clay(-0.7, 2.15, 0.2, 0.35, 0.05), clay(0.45, 1.6, 0.6, -0.25, -0.1), at(box(3, 0.7, 1.6, "#8f5227"), 0, 1.0, 0));
    return g;
  } },
  clock: { set: "robux", bg: "clock", dir: [0.22, 0.14, 1], make() {
    const g = G(at(cyl(2, 2, 0.7, "#ffc02b", { rough: 0.35 }), 0, 0, 0, Math.PI / 2), at(ring(1.86, 0.24, "#ffc02b", { rough: 0.35, id: undefined }), 0, 0, 0.35), at(cyl(1.68, 1.68, 0.1, "#fff8ea"), 0, 0, 0.34, Math.PI / 2));
    for (let i = 0; i < 12; i++) { const a = i * Math.PI / 6; g.add(at(size(ball(i % 3 ? 0.075 : 0.13, "#8a4b1e"), 1, 1, 0.5), Math.sin(a) * 1.36, Math.cos(a) * 1.36, 0.4)); }
    g.add(at(box(0.2, 1.2, 0.14, INK), 0, 0.5, 0.5), at(box(0.24, 0.95, 0.14, "#e8312f"), 0.4, -0.23, 0.5, 0, 0, Math.PI * 1 / 3), at(ball(0.2, INK), 0, 0, 0.52));
    for (const s of [-1, 1]) g.add(at(size(ball(0.62, "#e8413c"), 1, 0.72, 0.9), s * 1.28, 1.88, 0, 0, 0, -s * 0.6), at(cyl(0.14, 0.2, 0.7, "#8a4b1e"), s * 1.2, -1.95, 0, 0, 0, s * 0.5));
    g.add(at(cyl(0.09, 0.09, 0.5, "#8a4b1e"), 0, 2.15, 0), at(ball(0.2, "#ffc02b"), 0, 2.42, 0));
    return g;
  } },
  shelf: { set: "robux", bg: "shelf", dir: [0.2, 0.2, 1], make() {
    const g = G(), wood = "#c27a3a", id = newId();
    for (const x of [-2, 2]) g.add(at(box(0.3, 4.4, 1.3, wood), x, 0.1, 0)); g.add(at(box(4, 4.2, 0.12, "#7a431d"), 0, 0.1, -0.6));
    for (const y of [-1.95, 0.05]) g.add(at(box(3.9, 0.28, 1.4, "#e09a52"), 0, y, 0.05)); g.add(at(box(4.7, 0.4, 1.6, "#e8413c"), 0, 2.35, 0.05));
    g.add(at(size(mound({ steps: 4 }), 0.75, 0.85, 0.6), -1.02, 0.2, 0.1), at(gem(0.62), 0.25, 0.85, 0.3), at(cyl(0.2, 0.26, 0.7, "#fff1dc"), 1.25, 0.55, 0.2), at(size(ball(0.58, "#a24fe0"), 1, 0.72, 1), 1.25, 1.05, 0.2), at(ball(0.12, "#fff"), 1.1, 1.25, 0.65), at(ball(0.1, "#fff"), 1.45, 1.1, 0.68));
    g.add(at(size(ball(0.62, "#5fd04a"), 1, 1, 0.9), -1.1, -1.2, 0.2), at(cyl(0.22, 0.22, 0.35, "#fff1dc"), -1.1, -0.55, 0.2), at(cyl(0.27, 0.27, 0.18, "#8a4b1e"), -1.1, -0.38, 0.2), at(sugar(1.0), 0.15, -1.3, 0.2, 0, 0.35), at(cyl(0.52, 0.46, 0.95, "#ffb52e"), 1.25, -1.33, 0.2), at(cyl(0.58, 0.58, 0.24, "#fff1dc"), 1.25, -0.78, 0.2));
    return g;
  } },
  sugar: { set: "robux", bg: "sugar", dir: [0, 0.35, 1], make() {
    const g = G();
    return cubes(g, [[-1.75, 0.4, 1.35, 0.35], [-0.6, 0.4, 1.95, -0.15], [0.62, 0.4, 1.95, 0.2], [1.8, 0.4, 1.3, -0.35], [-1.0, 1.3, 1.0, 0.1], [0.15, 1.35, 1.25, -0.25], [1.2, 1.3, 0.85, 0.3], [-0.4, 2.2, 0.4, 0.3], [0.6, 2.15, 0.35, -0.2]], 1.0);
  } },
  amber: { set: "robux", bg: "amber", dir: [0, 0.35, 1], make() {
    const g = G(), j = (r, x, y, z, a, b, c, col) => at(gem(r, col), x, y, z, a, b, c);
    g.add(j(1.45, 0, 1.75, -0.2, 0.1, 0.2, 0, "#ffc21c"), j(1.05, -1.45, 0.72, 0.5, 0.15, 0.4, 0.3, "#ffad14"), j(1.05, 1.45, 0.72, 0.5, 0.15, 0.1, -0.3, "#ffad14"), j(1.0, 0, 0.35, 1.6, 0.2, 0.3, 0, "#ffd544"));
    g.add(at(star(0.4), -0.85, 2.45, 2.3, 0, 0, 0.2));
    return g;
  } },
  mound_frame: { set: "robux", bg: "frame", dir: [0, 0.12, 1], make() {
    const g = G(), col = ["#f23b3b", "#ff7a1f", "#ffb91f", "#f4e62e", "#5fd03f", "#22c3a6", "#2f9bf5", "#6a5cf0", "#d650d8"];
    col.forEach((c, i) => g.add(at(ring(2.2, 0.32, c, { arc: Math.PI * 2 / 9 }), 0, 0, 0, 0, 0, Math.PI / 2 - (i + 1) * Math.PI * 2 / 9)));
    g.add(at(cyl(2.1, 2.1, 0.1, "#bfe8ff"), 0, 0, -0.35, Math.PI / 2));
    g.add(at(size(mound(), 1.5, 1.5, 0.9), 0, -1.35, 0.3), at(size(flag("#e8413c", { h: 1.6, w: 1.0, t: 0.75 }), 0.8), 0, 0.75, 0.3));
    return g;
  } },

  first_sale: { set: "badges", bg: "veryeasy", dir: [0.5, 0.45, 1], make() {
    const g = G(at(coin(2.15), -0.55, 0.35, -1.6, -0.2, 0.42), at(box(2.05, 2.05, 2.05, "#fff3c2", { r: 0.24, rough: 0.3 }), 0, 0, 0));
    g.add(at(star(0.62, "#fffbe0"), 0.75, 1.25, 1.35, -0.2, 0.4), at(star(0.42, "#fffbe0"), -1.15, -0.55, 1.5, -0.2, 0.4));
    return g;
  } },
  first_camp: { set: "badges", bg: "veryeasy", dir: [0, 0.22, 1], make() {
    const g = G(at(flag("#e8312f", { h: 4.1, w: 2.9, t: 2 }), -0.6, 0.9, 0));
    g.add(at(size(ball(1, "#a7b0bb", { rough: 0.8 }), 2.2, 1.05, 1.4), 0, 0.3, 0), at(size(ball(1, "#8b95a3", { rough: 0.8 }), 0.75, 0.5, 0.6), 1.85, -0.3, 1.0));
    return g;
  } },
  first_instinct: { set: "badges", bg: "veryeasy", dir: [0, 0.12, 1], make() {
    const g = G(bulb({ color: "#dff6ff" }));
    g.add(at(size(sprout("#4fbf35"), 0.72, 1, 1), 0, 1.35, 1.33));
    g.add(at(size(ball(0.5, "#8f5227", { rough: 0.9 }), 1.25, 0.5, 0.5), 0, 0.42, 0.72));
    return g;
  } },
  together: { set: "badges", bg: "easy", dir: [0, 0.1, 1], make() {
    return G(at(antHead("#2f6df0", "#173a94", { look: 0.08 }), -0.98, 0, 0, 0, 0.18, -0.2), at(antHead("#ef4136", "#8e1715", { look: -0.08 }), 0.98, 0, 0.05, 0, -0.18, 0.2));
  } },
  night_market: { set: "badges", bg: "easy", dir: [0, 0.1, 1], make() {
    const g = G(), fur = "#efe6fa", w = "#9a7ff0", wing = (s, hind) => { const o = G(); o.add(size(ball(1, hind ? "#c3b2ff" : w), hind ? 1.0 : 1.5, hind ? 0.85 : 1.15, 0.14)); if (!hind) o.add(at(size(ball(0.52, "#ffd84f"), 1, 1, 0.35), s * 0.25, 0.05, 0.12), at(size(ball(0.26, "#4b3a94"), 1, 1, 0.5), s * 0.25, 0.05, 0.25)); return o; };
    for (const s of [-1, 1]) g.add(at(wing(s, true), s * 1.35, -1.1, -0.45, 0, 0, -s * 0.5), at(wing(s), s * 1.75, 0.2, -0.3, 0, 0, s * 0.35));
    g.add(at(size(ball(0.85, fur, { rough: 0.9 }), 0.85, 1.2, 0.8), 0, -1.05, 0), at(size(ring(0.62, 0.24, "#c3b2ff", { rough: 0.9 }), 1, 1, 0.9), 0, -0.3, 0.1, Math.PI / 2), at(ball(0.95, fur, { rough: 0.9 }), 0, 0.45, 0.2), at(size(face(), 0.95), 0, 0.45, 0.2));
    for (const s of [-1, 1]) g.add(tube([[s * 0.35, 1.2, 0.3], [s * 0.6, 1.7, 0.3], [s * 1.15, 1.85, 0.3]], 0.16, "#6f56b8"));
    g.add(at(moon("#ffe27a", 1.0), 0, 3.0, -0.2, 0, 0, 0.5));
    return g;
  } },
  first_queen: { set: "badges", bg: "easy", dir: [0, 0.12, 1], make() {
    const g = G(), arch = r => [[-r, -1.9], [r, -1.9], ...Array.from({ length: 25 }, (_, i) => { const a = Math.PI * i / 24; return [Math.cos(a) * r, Math.sin(a) * r + 0.2]; })];
    g.add(extrude(arch(2.25), 0.5, "#b97239", { bevel: 0.12, rough: 0.8 }), at(extrude(arch(1.75), 0.55, "#ffcf63", { bevel: 0.08 }), 0, 0, 0.06), at(extrude(arch(1.5), 0.6, "#3a1a33", { bevel: 0.02, rough: 1 }), 0, 0, 0.1));
    const q = G(antHead("#d977d0", "#7d2f79"), at(size(crown({ points: 5, gems: ["#e8413c"] }), 0.62, 0.7, 0.62), 0, 0.82, 0.1));
    g.add(at(size(q, 1.12), 0.2, -0.62, 1.75, 0, -0.1, -0.16), at(box(5, 0.5, 3.4, "#96552a", { rough: 0.8 }), 0, -2.05, 0.5));
    for (const x of [-0.75, 1.35]) g.add(at(size(ball(0.27, "#7d2f79"), 1.1, 0.8, 1), x, -1.68, 2.1));
    return g;
  } },
  first_boss: { set: "badges", bg: "easy", dir: [0.15, 0.12, 1], make() {
    const g = G(), arm = "#6fbf3a", id = newId();
    g.add(blade([[1.3, -2.4], [1.55, -0.8], [0.95, 0.9], [0.1, 1.75]], 1.25, 0.95, 0.6, arm, { teeth: [0.3, 0.47, 0.64], side: 1, tooth: 0.55, toothColor: "#ffe9b8", id }));
    g.add(at(blade([[0.35, 2.0], [-1.1, 2.0], [-2.1, 0.8], [-2.0, -0.9], [-1.2, -2.2]], 1.15, 0.12, 0.45, "#92db4e", { teeth: [0.38, 0.54, 0.7], side: 1, tooth: 0.55, toothColor: "#ffe9b8" }), 0, 0, 0.15));
    g.add(at(size(ball(0.68, "#4d9128"), 1, 1, 0.8), 0.35, 1.95, 0.2), at(size(ball(0.78, "#4d9128"), 1, 1, 0.8), 1.3, -2.35, 0.1));
    const crack = pts => tube(pts.map(([x, y]) => [x, y, 0.47]), 0.075, INK, { straight: true, noShadow: true });
    g.add(crack([[-1.45, 2.05], [-1.2, 1.7], [-1.5, 1.45], [-1.1, 1.15]]), crack([[-1.2, 1.7], [-0.85, 1.75]]), crack([[-2.45, 0.35], [-2.05, 0.15], [-2.2, -0.1], [-1.75, -0.25]]), crack([[1.75, -1.6], [1.35, -1.35], [1.55, -1.05], [1.1, -0.8], [1.3, -0.45]]));
    return g;
  } },
  millionaire: { set: "badges", bg: "medium", dir: [0.6, 0.5, 1], make() {
    const g = G(); const l = [];
    for (let y = 0; y < 3; y++) for (const x of [0, 1]) for (const z of [0, 1]) l.push([x * 1.04 - 0.52 + (y % 2) * 0.05, y * 1.02, z * 1.04 - 0.52, (y % 2 ? 0.05 : -0.04)]);
    l.push([-0.45, 3.06, 0.4, 0.1], [0.55, 3.06, -0.35, -0.12], [0, 4.08, 0, 0.35]);
    l.push([-1.75, 0, 0.75, 0.3], [0.55, 0, 1.95, -0.3], [1.8, 0, -0.1, 0.15]);
    return cubes(g, l);
  } },
  collector: { set: "badges", bg: "medium", dir: [0, 0.75, 1], make() {
    const g = G(), page = s => { const m = extrude([[0, 0], [0.5, 0.3], [1.3, 0.38], [2.4, 0.14], [2.4, -0.2], [0, -0.3]], 3.2, "#fff8e8", { bevel: 0.03 }); m.scale.x = s; m.material.side = T.DoubleSide; return m; };
    g.add(at(box(5.3, 0.22, 3.7, "#2f7de0"), 0, -0.38, 0), page(1), page(-1), at(box(0.1, 0.5, 3.3, "#d8c7a0"), 0, -0.05, 0));
    const set = [["#a5622f", "#c07a3e"], ["#d9503f", "#f0705c"], ["#3f8fe0", "#66b0f5"], ["#55b53d", "#7bd35f"]];
    [[-1.25, -0.75], [1.25, -0.75], [-1.25, 0.8], [1.25, 0.8]].forEach(([x, z], i) => g.add(at(size(mound({ colors: set[i], steps: 4 }), 0.74, 0.85, 0.66), x, 0.32, z, 0, 0)));
    return g;
  } },
  week: { set: "badges", bg: "medium", dir: [0.18, 0.1, 1], make() {
    const g = G(at(box(3.7, 3.6, 0.4, "#fff8ea", { r: 0.18 }), 0, 0, 0), at(box(3.8, 0.95, 0.5, "#e8413c", { r: 0.18 }), 0, 1.5, 0.02));
    for (const x of [-1.05, 1.05]) g.add(at(size(ring(0.3, 0.1, "#c3cedb"), 0.8, 1.3, 1), x, 1.95, 0.2, 0, 1.0));
    g.add(at(extrude([[-0.72, 1], [0.78, 1], [0.78, 0.55], [0.08, -1.05], [-0.48, -1.05], [0.16, 0.5], [-0.72, 0.5]], 0.14, "#3b2a78", { bevel: 0.05 }), 0.72, -0.4, 0.3));
    g.add(at(size(antHead("#f5852b", "#9a4516"), 0.82), -1.15, -1.0, 0.75, 0, 0.12, 0.08));
    return g;
  } },
  supercolony: { set: "badges", bg: "medium", dir: [0, 0.25, 1], make() {
    const g = G(size(mound(), 2.2, 1.55, 1.7));
    g.add(at(flag("#ffc42e", { h: 2.6, w: 1.6, t: 1.15 }), 0, 2.1, -0.1), at(flag("#e8413c", { h: 2.5, w: 1.6, t: 1.15 }), 1.2, 1.25, 0.2, 0, 0, -0.18), at(flag("#3f9df0", { h: 2.5, w: 1.6, t: 1.15, dir: -1 }), -1.2, 1.25, 0.2, 0, 0, 0.18));
    return g;
  } },
  all_bosses: { set: "badges", bg: "hard", dir: [0, 0.08, 1], make() {
    const g = G(), t = G(), m = G(), w = G(), jaw = (s, c, r = 0.16) => tube([[s * 0.35, -0.5, 0.85], [s * 0.72, -0.8, 1.15], [s * 0.18, -1.12, 1.35]], r, c);
    t.add(size(ball(1, "#f2deb8"), 1, 1.05, 0.95), eyes(0.27, 0.4, 0.1, 0.85, { brow: "#7a4a22" }), jaw(1, INK), jaw(-1, INK));
    for (const s of [-1, 1]) t.add(tube([[s * 0.4, 0.8, 0.2], [s * 0.6, 1.2, 0.3], [s * 0.95, 1.3, 0.4]], 0.1, "#b98a55"));
    m.add(extrude([[-1.0, 0.7], [-0.5, 0.82], [0.5, 0.82], [1.0, 0.7], [0.9, 0.1], [0.28, -1.0], [-0.28, -1.0], [-0.9, 0.1]], 0.6, "#6fc23c", { bevel: 0.28 }), at(size(eyes(0.36, 0.76, 0.42, 0.62, { brow: "#2f6a18" }), 1), 0, 0, 0), at(box(0.42, 0.1, 0.14, INK), 0, -0.68, 0.6));
    for (const s of [-1, 1]) m.add(tube([[s * 0.3, 0.95, 0.2], [s * 0.42, 1.45, 0.2], [s * 0.85, 1.75, 0.3]], 0.1, "#3f8a22"));
    w.add(size(ball(1, "#ffce36"), 1, 1.05, 0.95), at(size(mesh(new T.SphereGeometry(1.03, 48, 24, 0, Math.PI * 2, 0, 0.85), "#33201a"), 1, 1.05, 0.96), 0, 0, 0), at(size(ball(0.7, "#e6f7ff"), 0.5, 1.15, 0.15), 1.05, 0.95, -0.8, 0, 0, -0.8), eyes(0.27, 0.4, 0.05, 0.85, { brow: "#33201a" }), jaw(1, "#7a3210", 0.12), jaw(-1, "#7a3210", 0.12));
    for (const s of [-1, 1]) w.add(tube([[s * 0.35, 0.9, 0.2], [s * 0.45, 1.35, 0.3], [s * 0.8, 1.5, 0.4]], 0.09, "#33201a"));
    g.add(at(size(t, 0.98), -1.95, -0.3, 0, 0, 0.12), at(size(w, 0.98), 1.95, -0.3, 0, 0, -0.12), at(size(m, 1.08), 0, 0.35, 0.7));
    return g;
  } },
  royal_family: { set: "badges", bg: "hard", dir: [0, 0.14, 1], make() {
    const g = G(), c = [["#e8413c"], ["#3f9df0"], ["#5fd04a"], ["#a24fe0"], ["#ff6fb0"], ["#22c3c0"]];
    c.forEach((gems, i) => { const a = Math.PI / 2 - i * Math.PI / 3; g.add(at(size(crown({ points: 5, gems, lining: gems[0], pearl: gems[0] }), 0.72, 0.85, 0.72), Math.cos(a) * 2.15, Math.sin(a) * 2.0 - 0.4, 0, 0.1)); });
    return g;
  } },
  veteran: { set: "badges", bg: "hard", dir: [0, 0.12, 1], make() {
    const g = G(), one = s => { const o = blade([[1.75, -2.2], [0.75, -1.1], [-0.75, 0.2], [-1.55, 1.45], [-0.85, 2.6]], 1.25, 0.14, 0.42, "#8e2a1c", { teeth: [0.5, 0.63, 0.76], side: -1, tooth: 0.5 }); o.add(at(size(ball(0.78, "#5a1710"), 1, 1, 0.75), 1.75, -2.1, 0)); return s > 0 ? o : G(at(o, 0, 0, 0, 0, Math.PI)); };
    g.add(at(one(1), 0, 0, 0.45), at(one(-1), 0, 0, -0.3));
    return g;
  } },
  titan: { set: "badges", bg: "veryhard", dir: [0, 0.42, 1], make() {
    const g = G(), b = G(), sh = "#2456c9", dk = "#152a66";
    b.add(at(size(ball(1, sh, { rough: 0.25 }), 2.05, 1.55, 1.9), 0, 0.35, -1.2), at(size(ball(1, "#2f6df0", { rough: 0.25 }), 1.5, 1.05, 1.0), 0, 0.1, 0.35), at(size(ball(1, dk), 1.0, 0.85, 0.8), 0, -0.2, 1.15));
    b.add(eyes(0.33, 0.5, -0.05, 1.8, { brow: "#ffc42e" }));
    b.add(tube([[0, 0.5, 1.4], [0, 1.4, 2.0], [0, 2.2, 1.9]], 0.26, "#ffc42e"), tube([[0, 2.0, 1.95], [-0.35, 2.45, 1.8], [-0.7, 2.65, 1.6]], 0.17, "#ffc42e"), tube([[0, 2.0, 1.95], [0.35, 2.45, 1.8], [0.7, 2.65, 1.6]], 0.17, "#ffc42e"), tube(Array.from({ length: 9 }, (_, i) => { const a = 0.35 + i * 0.2; return [0, 0.35 + Math.sin(a) * 1.56, -1.2 + Math.cos(a) * 1.91]; }), 0.07, dk));
    for (const s of [-1, 1]) { for (const [i, z] of [0.5, -0.4, -1.4].entries()) b.add(tube([[s * 1.0, -0.2, z], [s * (1.9 + i * 0.5), 0.1 + i * 0.75, z + 0.1], [s * (1.7 + i * 0.95), -2.5 + i * 0.85, z + 0.3]], 0.2, "#3a57b8"));
      b.add(tube([[s * 0.45, -0.6, 1.7], [s * 0.85, -0.95, 2.0], [s * 0.35, -1.25, 2.2]], 0.13, "#ffc42e"), tube([[s * 0.7, 0.3, 1.4], [s * 1.25, 0.65, 1.8], [s * 1.5, 0.45, 2.0]], 0.09, "#8fb2ff")); }
    g.add(b, at(size(mound({ steps: 4 }), 0.78, 0.68, 0.7), 0, -2.75, 1.6));
    return g;
  } },
  all_instincts: { set: "badges", halo: "#ffe45c", bg: "veryhard", dir: [0, 0.06, 1], make() {
    const g = G(size(ball(1, "#ffe873", { glow: 0.35, rough: 0.3 }), 1.95, 1.8, 1));
    for (const s of [-1, 1]) g.add(tube([[s * 0.7, 1.6, 0], [s * 1.0, 2.25, 0], [s * 1.75, 2.6, 0]], 0.18, "#ffd23a", { glow: 0.3 }), at(ball(0.33, "#fff6c0", { glow: 0.4 }), s * 1.8, 2.62, 0), at(size(ball(0.42, "#1c1210"), 0.7, 1.1, 0.6), s * 1.5, 0.05, 0.66), at(ball(0.11, "#fff", { glow: 0.6 }), s * 1.5 - 0.08, 0.25, 0.95), tube([[s * 0.8, -1.5, 0.3], [s * 1.0, -2.05, 0.4], [s * 0.3, -2.35, 0.5]], 0.2, "#c77a12"));
    const z = 1.05, wood = "#7a3f18", id = newId(), leaf = newId();
    g.add(tube([[0, -1.15, z - 0.1], [0.04, -0.5, z], [0, 0.2, z]], 0.2, wood, { id }), tube([[0, -0.35, z], [-0.35, 0, z], [-0.6, 0.35, z]], 0.11, wood, { id }), tube([[0, -0.45, z], [0.4, -0.05, z], [0.6, 0.3, z]], 0.11, wood, { id }), tube([[-0.5, -1.25, z - 0.15], [0, -1.08, z - 0.1], [0.5, -1.25, z - 0.15]], 0.12, wood, { id }));
    for (const [x, y, r] of [[-0.68, 0.42, 0.46], [0.68, 0.42, 0.46], [0, 0.45, 0.5], [-0.36, 0.88, 0.46], [0.36, 0.88, 0.46]]) g.add(at(size(ball(r, "#3fae35", { id: leaf }), 1, 1, 0.6), x, y, z + 0.05));
    for (const [x, y] of [[-0.7, 0.4], [0.62, 0.5], [0, 0.75]]) g.add(at(ball(0.11, "#ff5a4a"), x, y, z + 0.35));
    return g;
  } },
  trillionaire: { set: "badges", bg: "veryhard", dir: [0, 0.3, 1], make() {
    const g = G(heap(2.0, 3.1, 9, 18), at(heap(1.45, 1.75, 4, 12), -1.5, 0, 0.4), at(heap(1.4, 1.5, 6, 12), 1.55, 0, 0.5), at(flag("#ffc42e", { h: 2.1, w: 1.75, t: 1.15 }), 0, 2.8, 0));
    return cubes(g, [[-0.95, 0.35, 1.9, 0.3], [0.15, 0.35, 2.05, -0.2], [1.25, 0.33, 1.85, 0.25, 0.9], [-2.05, 0.3, 1.55, -0.2, 0.8], [2.2, 0.3, 1.5, -0.3, 0.75]], 0.85);
  } },
  // Drawn flat by page.js: a black question mark on green and nothing else.
  secret: { set: "badges", bg: "secret", question: true },
};
