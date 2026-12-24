// Shapes for the store and badge icons. Runs in the browser page that render.mjs opens.
// Every mesh has an `id`; a thin line is drawn where two ids meet and a thick one round the whole subject.
import * as T from "three";
import { RoundedBoxGeometry } from "three/addons/geometries/RoundedBoxGeometry.js";
let next = 1;
export const newId = () => next++;
export const INK = "#24140f";
export const G = (...kids) => { const g = new T.Group(); for (const k of kids.flat()) g.add(k); return g; };
export const at = (o, x = 0, y = 0, z = 0, rx = 0, ry = 0, rz = 0) => { o.position.set(x, y, z); o.rotation.set(rx, ry, rz); return o; };
export const size = (o, x, y = x, z = x) => { o.scale.set(x, y, z); return o; };
export function mesh(geo, color, o = {}) {
  const m = new T.Mesh(geo, new T.MeshStandardMaterial({ color, roughness: o.rough ?? 0.5, metalness: 0,
    emissive: o.glow ? color : 0, emissiveIntensity: o.glow ?? 0, side: o.two ? T.DoubleSide : T.FrontSide, flatShading: !!o.flat }));
  m.castShadow = !o.noShadow; m.receiveShadow = true; m.userData.id = o.id ?? newId();
  return m;
}
export const ball = (r, c, o) => mesh(new T.SphereGeometry(r, 48, 32), c, o);
export const box = (x, y, z, c, o = {}) => mesh(new RoundedBoxGeometry(x, y, z, 5, o.r ?? Math.min(x, y, z) * 0.18), c, o);
export const cyl = (a, b, h, c, o = {}) => mesh(new T.CylinderGeometry(a, b, h, o.n ?? 56, 1, !!o.open), c, o);
export const ring = (r, t, c, o = {}) => mesh(new T.TorusGeometry(r, t, 20, 72, o.arc ?? Math.PI * 2), c, o);
export const lathe = (pts, c, o) => mesh(new T.LatheGeometry(pts.map(p => new T.Vector2(...p)), 64), c, { two: true, ...o });
export function tube(pts, r, c, o = {}) {
  const v = pts.map(p => new T.Vector3(...p));
  const curve = o.straight ? v.slice(1).reduce((k, p, i) => (k.add(new T.LineCurve3(v[i], p)), k), new T.CurvePath()) : new T.CatmullRomCurve3(v);
  const id = o.id ?? newId();
  return G(mesh(new T.TubeGeometry(curve, 48, r, 16), c, { ...o, id }), [v[0], v.at(-1)].map(p => at(ball(r, c, { ...o, id }), p.x, p.y, p.z)));
}
export function extrude(pts, depth, c, o = {}) {
  const s = new T.Shape(pts.map(p => new T.Vector2(...p)));
  const b = o.bevel ?? 0.06;
  const g = new T.ExtrudeGeometry(s, { depth, bevelEnabled: b > 0, bevelSize: b, bevelThickness: b, bevelSegments: 5, curveSegments: 24 });
  g.translate(0, 0, -depth / 2);
  return mesh(g, c, o);
}
export function rng(seed) { return () => { seed = (seed * 16807) % 2147483647; return seed / 2147483647; }; }
// A lumpy, faceted bit of cookie.
export function crumb(r, c, seed, chips = 2) {
  const rnd = rng(seed * 7919 + 13), g = new T.IcosahedronGeometry(r, 2), p = g.attributes.position, seen = {};
  const dirs = Array.from({ length: 8 }, () => [new T.Vector3(rnd() - 0.5, rnd() - 0.5, rnd() - 0.5).normalize(), 0.74 + rnd() * 0.16]);
  for (let i = 0; i < p.count; i++) {
    const v = new T.Vector3().fromBufferAttribute(p, i);
    for (const [d, k] of dirs) { const over = v.dot(d) - r * k; if (over > 0) v.addScaledVector(d, -over); }
    p.setXYZ(i, v.x, v.y, v.z);
  }
  g.computeVertexNormals();
  const id = newId(), out = G(mesh(g, c, { id, rough: 0.8 }));
  for (let i = 0; i < chips; i++) {
    const a = rnd() * 2.4 - 1.2, b = rnd() * 1.1 - 0.2;
    out.add(at(size(ball(r * 0.2, "#5a2c14"), 1, 0.85, 0.6), Math.sin(a) * Math.cos(b) * r * 0.82, Math.sin(b) * r * 0.82, Math.cos(a) * Math.cos(b) * r * 0.82));
  }
  return out;
}
// Sugar cube with a pale blue shade, as the game's own.
export const sugar = (s, o) => box(s, s, s, "#ffffff", { r: s * 0.12, rough: 0.7, ...o });
// Cut gem, point down.
export function gem(r, c = "#ff9416") {
  const id = newId();
  return G(at(mesh(new T.CylinderGeometry(r * 0.6, r, r * 0.42, 8), c, { flat: true, id, rough: 0.25 }), 0, r * 0.21), at(mesh(new T.ConeGeometry(r, r * 1.05, 8), c, { flat: true, id, rough: 0.25 }), 0, -r * 0.525, 0, Math.PI));
}
// Big friendly face on a ball of radius 1 that looks to +Z.
export function face(o = {}) {
  const g = G(), look = o.look ?? 0;
  for (const s of [-1, 1]) {
    g.add(at(size(ball(0.36, "#ffffff", { rough: 0.3 }), 0.82, 1.1, 0.45), s * 0.36, 0.12, 0.83, -0.1, s * 0.36));
    g.add(at(size(ball(0.21, "#1c1210", { rough: 0.25 }), 0.9, 1.12, 0.45), s * 0.33 + look, 0.1, 0.99, -0.1, s * 0.3));
    g.add(at(ball(0.07, "#ffffff", { glow: 0.6 }), s * 0.33 + look - 0.05, 0.2, 1.085));
    if (o.cheeks !== false) g.add(at(size(ball(0.15, o.cheek ?? "#ff7f7a", { rough: 0.8 }), 1, 0.7, 0.3), s * 0.66, -0.26, 0.72, 0.2, s * 0.75));
    if (o.brows) g.add(at(box(0.44, 0.12, 0.14, INK), s * 0.38, 0.55, 0.88, -0.4, s * 0.3, s * o.brows));
  }
  if (o.smile !== false) g.add(at(ring(0.24, 0.045, INK, { arc: Math.PI * 0.8 }), 0, -0.24, 0.93, 0.25, 0, Math.PI * 1.1));
  return g;
}
export function antHead(c, dark, o = {}) {
  const id = newId(), g = G(size(ball(1, c, { id }), 1.04, 0.96, 1), face(o));
  for (const s of [-1, 1]) {
    g.add(tube([[s * 0.35, 0.8, 0.2], [s * 0.55, 1.3, 0.25], [s * 1.0, 1.62, 0.35]], 0.1, dark));
    g.add(at(ball(0.18, dark), s * 1.02, 1.64, 0.36));
  }
  return g;
}
// A whole ant walking to +X with its face turned to the viewer. Three body parts, six legs, two feelers.
export function ant(c = "#f5852b", dark = "#9a4516", o = {}) {
  const g = G(), turn = o.turn ?? -0.5;
  g.add(at(size(ball(0.78, c), 1.2, 0.95, 0.95), -1.38, 1.4, 0, 0, 0, -0.28));
  g.add(at(size(ball(0.5, c), 1.15, 0.85, 0.9), -0.22, 1.12, 0));
  // Seen with the usual turn of -0.35 the far legs show between the near ones, so that all six can be counted.
  for (const s of [1, -1]) for (const i of [-1, 0, 1]) {
    const x = -0.22 + i * 0.26, foot = -0.35 + i * 0.9 + (s > 0 ? 0 : -0.03);
    g.add(tube(s > 0 ? [[x, 0.95, 0.35], [(x + foot) / 2 + i * 0.12, 1.12, 0.85], [foot, 0, 1.15]] : [[x, 0.95, -0.3], [(x + foot) / 2 + i * 0.12, 0.98, -0.6], [foot, 0, -0.3]], 0.105, dark));
  }
  const head = size(antHead(c, dark, o), o.head ?? 0.9);
  g.add(at(head, 1.05, 1.72, 0.12, -0.05, -turn, 0));
  return g;
}
