// One entry per picture: background, camera and subject. `dir` is where the camera stands.
import * as T from "three";
import { G, at, size, ball, box, cyl, ring, lathe, tube, extrude, crumb, sugar, gem, ant, antHead, face, mesh, newId, rng, INK } from "./kit.js";
export const BG = { pass: "#ffc531", pack: "#4fc04a", sugar: "#ff86b8", amber: "#ff8f2b", clock: "#3f9df0", shelf: "#1fb5a6",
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
};
