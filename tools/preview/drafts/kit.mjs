// Shared drawing kit for UI drafts, in the manner of the loading screen: flat shapes, one light, cut block letters.
// Everything returns SVG text. Coordinates are pixels. Nothing here is round on purpose except the light itself.
export const C = { ink: "#140e12", night: "#0c1313", light: "#ffe9b2", rim: "#763220", clay: "#c25a2a", rust: "#a43a1e",
  glow: ["#96401f", "#ab5529", "#be6632", "#d27a3a", "#e78f42", "#f2a453", "#f6ba74", "#fbd193", "#ffe9b2"],
  moon: ["#263c38", "#3a5650", "#426257", "#57756a", "#688770", "#96be8c", "#f6ecbe"], leaf: "#35633f" };
let seed = 7; export const reseed = n => { seed = n; };
export const rnd = (a = -1, b = 1) => { seed = (seed * 16807) % 2147483647; return a + (seed / 2147483647) * (b - a); };
const P = pts => pts.map(p => p[0].toFixed(1) + "," + p[1].toFixed(1)).join(" ");
export const poly = (pts, fill, extra = "") => `<polygon points="${P(pts)}" fill="${fill}" ${extra}/>`;
export const line = (pts, color, w) => `<polyline points="${P(pts)}" fill="none" stroke="${color}" stroke-width="${w}" stroke-linejoin="bevel" stroke-linecap="butt"/>`;
// A hand-cut slab: four crooked sides, corners cut off. wob = how crooked in px, cut = size of the cut corners.
export function slabPts(x, y, w, h, { cut = 6, wob = 2 } = {}) {
  const j = () => rnd() * wob, c = () => cut * rnd(0.6, 1.4);
  return [[x + c(), y + j()], [x + w - c(), y + j()], [x + w + j(), y + c()], [x + w + j(), y + h - c()],
    [x + w - c(), y + h + j()], [x + c(), y + h + j()], [x + j(), y + h - c()], [x + j(), y + c()]];
}
// lip = colour of the lower edge, lipH its height; edge = dark outline colour.
export function slab(x, y, w, h, { fill = C.ink, lip, lipH = 5, edge, edgeW = 3, cut, wob, extra = "" } = {}) {
  const p = slabPts(x, y, w, h, { cut, wob }); let s = "";
  const down = p.map(q => [q[0], q[1] + (lip ? lipH : 0)]);
  if (edge) s += poly(down, edge, `stroke="${edge}" stroke-width="${edgeW * 2}" stroke-linejoin="miter"`) + poly(p, edge, `stroke="${edge}" stroke-width="${edgeW * 2}"`);
  if (lip) s += poly([p[7], p[6], p[5], p[4], p[3], p[2]].concat([[p[2][0], p[3][1]]]).map((q, i) => q), lip) + poly(down, lip);
  return s + poly(p, fill, extra);
}
// Cut letters on a grid 14 high. Outline first, then holes.
const G = {
  A: [11, "3,0 8,0 11,14 7.2,14 6.8,11 4.2,11 3.8,14 0,14", "4.8,8 6.2,8 5.7,4"], B: [10, "0,0 8,0 9.5,1.5 9.5,5.4 8.5,6.6 10,8 10,12 8,14 0,14", "3.6,3 6,3 6,5.3 3.6,5.3", "3.6,8.3 6.4,8.3 6.4,11 3.6,11"],
  C: [10, "3,0 10,0 10,4 4.8,4 4,4.8 4,9.2 4.8,10 10,10 10,14 3,14 0,11 0,3"], D: [10.5, "0,0 7,0 10.5,3.5 10.5,10.5 7,14 0,14", "3.8,3.5 5.8,3.5 6.8,4.6 6.8,9.4 5.8,10.5 3.8,10.5"],
  E: [9, "0,0 9,0 8.8,3.6 3.8,3.6 3.8,5.3 7.8,5.3 7.8,8.6 3.8,8.6 3.8,10.4 9,10.4 9,14 0,14"], F: [9, "0,0 9,0 8.8,3.8 3.9,3.8 3.9,5.8 8,5.8 7.8,9.2 3.9,9.2 3.9,14 0,14"],
  G: [10.5, "3,0 10,0 10,3.8 4.8,3.8 4,4.8 4,9.4 4.8,10.4 6.8,10.4 6.8,9.2 5.6,9.2 5.6,6.2 10.5,6.2 10.5,14 3,14 0,11 0,3"], H: [10.5, "0,0 3.9,0 3.9,5 6.6,5 6.6,0 10.5,0 10.5,14 6.6,14 6.6,8.8 3.9,8.8 3.9,14 0,14"],
  I: [4, "0,0 4,0 4,14 0,14"], J: [8.5, "4.5,0 8.5,0 8.5,11 5.8,14 1.5,14 0,12.5 0,9 3.6,9 3.6,10.4 4.5,10.4"], K: [10.8, "0,0 3.9,0 3.9,4.6 6.4,0 10.6,0 7.3,6.6 10.8,14 6.6,14 3.9,8.6 3.9,14 0,14"],
  L: [8.8, "0,0 3.9,0 3.9,10.2 8.8,10.2 8.8,14 0,14"], M: [13.5, "0.4,0 4.6,0 6.8,5 9,0 13.1,0 13.5,14 9.8,14 9.6,6.4 7.8,10.6 5.8,10.6 3.9,6.4 3.7,14 0,14"], N: [11, "0,0 3.8,0 7.2,6.6 7.2,0 11,0 11,14 7.3,14 3.8,7.4 3.8,14 0,14"],
  O: [11, "3.3,0 7.7,0 11,3.3 11,10.7 7.7,14 3.3,14 0,10.7 0,3.3", "4.8,4 6.2,4 7.1,5 7.1,9 6.2,10 4.8,10 3.9,9 3.9,5"], P: [10, "0,0 7.8,0 10,2.2 10,7.2 7.8,9.6 3.9,9.6 3.9,14 0,14", "3.9,3.5 6.2,3.5 6.2,6.2 3.9,6.2"],
  Q: [11.4, "3.3,0 7.7,0 11,3.3 11,10 9.8,11.2 11.4,13 9,15.2 7.4,14 3.3,14 0,10.7 0,3.3", "4.8,4 6.2,4 7.1,5 7.1,9 6.2,10 4.8,10 3.9,9 3.9,5"], R: [10.6, "0,0 7.8,0 10,2.2 10,6.6 8.4,8.4 10.6,14 6.5,14 4.9,9.4 3.9,9.4 3.9,14 0,14", "3.9,3.5 6.2,3.5 6.2,6 3.9,6"],
  S: [9.8, "2.6,0 9.4,0 9.4,3.7 4.2,3.7 3.9,4.2 4.2,5 7.6,5 9.8,7.2 9.8,11.4 7.2,14 0.3,14 0.3,10.2 5.6,10.2 6,9.6 5.6,8.8 2.2,8.8 0,6.6 0,2.6"], T: [10.4, "0,0 10.4,0 10.4,3.9 7.2,3.9 7.2,14 3.2,14 3.2,3.9 0,3.9"],
  U: [10.4, "0,0 3.9,0 3.9,9.4 4.6,10.2 5.8,10.2 6.5,9.4 6.5,0 10.4,0 10.4,11 7.4,14 3,14 0,11"], V: [11, "0,0 4,0 5.5,7.6 7,0 11,0 7.8,14 3.2,14"], W: [14.5, "0,0 3.8,0 4.6,7.4 6,2 8.5,2 9.9,7.4 10.7,0 14.5,0 12.6,14 8.8,14 7.25,8.4 5.7,14 1.9,14"],
  X: [11, "0,0 4.2,0 5.5,3.4 6.8,0 11,0 7.9,7 11,14 6.8,14 5.5,10.4 4.2,14 0,14 3.1,7"], Y: [11, "0,0 4.1,0 5.5,4.4 6.9,0 11,0 7.5,9 7.5,14 3.5,14 3.5,9"], Z: [9.6, "0,0 9.6,0 9.6,3.8 4.6,10.2 9.6,10.2 9.6,14 0,14 0,10.4 5,3.8 0,3.8"],
  0: [10, "3,0 7,0 10,3 10,11 7,14 3,14 0,11 0,3", "4.5,3.8 5.5,3.8 6.3,4.8 6.3,9.2 5.5,10.2 4.5,10.2 3.7,9.2 3.7,4.8"], 1: [6.2, "2.4,0 6.2,0 6.2,14 2.3,14 2.3,4.6 0,5 0,1.6"], 2: [9.6, "0.2,0 7,0 9.6,2.6 9.6,6 5.2,10.2 9.6,10.2 9.6,14 0,14 0,10 5.7,4.8 5.7,3.8 0.2,3.8"],
  3: [9.6, "0,0 7.4,0 9.6,2.2 9.6,5.4 8.2,6.8 9.6,8.4 9.6,11.6 7.2,14 0,14 0,10.4 5.7,10.4 5.7,8.6 2,8.6 2,5.2 5.7,5.2 5.7,3.6 0,3.6"], 4: [10.4, "4,0 8.6,0 8.6,7.2 10.4,7.2 10.4,10.6 8.6,10.6 8.6,14 4.8,14 4.8,10.6 0,10.6 0,7.4", "4.8,7.2 4.8,4 3.2,7.2"],
  5: [9.6, "0,0 9,0 9,3.7 3.8,3.7 3.8,5 7.2,5 9.6,7.4 9.6,11.4 7,14 0,14 0,10.3 5.4,10.3 5.7,9.8 5.7,9 5.4,8.4 0,8.4"], 6: [10, "3,0 8.8,0 8.8,3.6 4.4,3.6 3.8,4.4 3.8,5.2 7.6,5.2 10,7.6 10,11.4 7.4,14 2.8,14 0,11.2 0,3", "3.8,8.4 5.8,8.4 6.3,9 6.3,10.4 5.8,11 4.4,11 3.8,10.4"],
  7: [9.4, "0,0 9.4,0 9.4,4 5.8,14 1.6,14 5,3.9 0,3.9"], 8: [10, "2.6,0 7.4,0 9.6,2.2 9.6,5.2 8.4,6.8 10,8.6 10,11.4 7.4,14 2.6,14 0,11.4 0,8.6 1.6,6.8 0.4,5.2 0.4,2.2", "4,3.2 6,3.2 6,5.2 4,5.2", "3.8,8.4 6.2,8.4 6.2,10.8 3.8,10.8"],
  9: [10, "7,14 1.2,14 1.2,10.4 5.6,10.4 6.2,9.6 6.2,8.8 2.4,8.8 0,6.4 0,2.6 2.6,0 7.2,0 10,2.8 10,11", "6.2,5.6 4.2,5.6 3.7,5 3.7,3.6 4.2,3 5.6,3 6.2,3.6"],
  ".": [3.8, "0,10.2 3.8,10.2 3.8,14 0,14"], ",": [3.8, "0,10.2 3.8,10.2 3.8,14 1.8,16.6 0,16.6"], "!": [4.2, "0,0 4.2,0 3.6,8.6 0.6,8.6", "0.2,10.4 4,10.4 4,14 0.2,14"], "?": [9, "0,0 6.8,0 9,2.2 9,5.6 5.9,8.6 2.3,8.6 2.3,6.4 5.2,4.6 5.2,3.7 0,3.7", "2.2,10.4 6,10.4 6,14 2.2,14"],
  "+": [9, "2.9,2.8 6.1,2.8 6.1,5.8 9,5.8 9,9 6.1,9 6.1,12 2.9,12 2.9,9 0,9 0,5.8 2.9,5.8"], "-": [7, "0,5.6 7,5.6 7,9.2 0,9.2"], "/": [7.4, "4.2,0 7.4,0 3.2,14 0,14"], ":": [3.8, "0,2.6 3.8,2.6 3.8,6.2 0,6.2", "0,10.2 3.8,10.2 3.8,13.8 0,13.8"],
  "%": [13, "8.4,0 11.6,0 4.8,14 1.6,14", "0,0 5,0 5,5.6 0,5.6", "8,8.4 13,8.4 13,14 8,14"], "'": [3.4, "0,0 3.4,0 2.6,4.6 0.6,4.6"], "&": [11, "2.4,0 7.4,0 9,1.6 9,4.6 7,6.6 8,7.6 9,6.4 11,8.4 9.8,10 11,12 8.6,14 7.4,13 6.4,14 2.2,14 0,11.8 0,8.6 2,6.8 0.8,5.2 0.8,1.8"],
  "#": [11, "2,0 4.6,0 4.3,3.4 6.5,3.4 6.8,0 9.4,0 9.1,3.4 11,3.4 11,6 8.9,6 8.7,8 11,8 11,10.6 8.5,10.6 8.2,14 5.6,14 5.9,10.6 3.7,10.6 3.4,14 0.8,14 1.1,10.6 0,10.6 0,8 1.3,8 1.5,6 0,6 0,3.4 1.7,3.4", "4.1,6 3.9,8 6.1,8 6.3,6"], ">": [8, "0,2 8,7.2 0,12.4 0,8.6 3,7.2 0,5.8"], "*": [10, "5,0 6.6,4.4 10,5 7.4,8 8.2,13 5,10.6 1.8,13 2.6,8 0,5 3.4,4.4"],
};
const GAP = 1.5;
export const textW = (s, h, gap = GAP) => { let w = 0; for (const c of s.toUpperCase()) w += c === " " ? 5 : (G[c]?.[0] ?? 0) + gap; return (w - gap) * h / 14; };
// Cut lettering; y is the TOP of the letters, h their height. align l|c|r. tilt = most degrees a letter may lean.
// lip draws the lower edge as in the game's logo; edge the dark outline. lit 0..1 with dim: the logo's own loading bar.
export function cutText(s, x, y, h, { fill = C.light, lip, lipH = h * 0.1, edge, edgeW = h * 0.09, align = "l", tilt = 3, gap = GAP, lit = 1, dim = "#6f5846", dimLip = "#55250f" } = {}) {
  s = s.toUpperCase(); const k = h / 14, w = textW(s, h, gap); if (align === "c") x -= w / 2; if (align === "r") x -= w;
  const x0 = x, a = [], b = [], c = [], id = "l" + Math.floor(rnd(0, 1e9));
  for (const ch of s) { if (ch === " ") { x += 5 * k; continue; } const g = G[ch]; if (!g) throw Error("no letter " + ch);
    const d = g.slice(1).map(r => "M" + r.trim().split(" ").join("L") + "Z").join(""), t = `rotate(${(rnd() * tilt).toFixed(1)} ${(x + g[0] * k / 2).toFixed(1)} ${(y + h / 2).toFixed(1)}) translate(${x.toFixed(1)} `;
    const at = dy => `transform="${t}${(y + dy).toFixed(1)}) scale(${k.toFixed(3)})" fill-rule="evenodd"`;
    if (edge) a.push(`<path d="${d}" ${at(lip ? lipH / 2 : 0)} fill="${edge}" stroke="${edge}" stroke-width="${2 * (edgeW + (lip ? lipH / 2 : 0)) / k}"/>`);
    if (lip) b.push(f => `<path d="${d}" ${at(lipH)} fill="${f}"/>`); c.push(f => `<path d="${d}" ${at(0)} fill="${f}"/>`); x += (g[0] + gap) * k; }
  const draw = (f, l) => (lip ? b.map(q => q(l)).join("") : "") + c.map(q => q(f)).join("");
  let out = a.join(""); if (lit < 1) out += draw(dim, dimLip) + `<clipPath id="${id}"><rect x="${x0 - h}" y="${y - h}" width="${h + w * lit}" height="${h * 3}"/></clipPath><g clip-path="url(#${id})">${draw(fill, lip)}</g>`; else out += draw(fill, lip);
  return out;
}
// Plain text in a built-in Roblox face. y is the baseline.
export const say = (s, x, y, size, { fill = C.light, align = "l", face = "Denk One", weight = 400 } = {}) => `<text x="${x}" y="${y}" font-family="${face}" font-weight="${weight}" font-size="${size}" fill="${fill}" text-anchor="${{ l: "start", c: "middle", r: "end" }[align]}">${String(s).replace(/&/g, "&amp;")}</text>`;
// The loading screen's ant, feet at x,y. k = size (1 = 320 px long). step 0..1 = where in its walk. load = leaf colour.
const GAST = [[-66,-62],[-96,-42],[-142,-34],[-186,-42],[-198,-54],[-182,-88],[-146,-116],[-106,-122],[-76,-104],[-64,-78]], THO = [[-34,-74],[-20,-90],[20,-108],[42,-106],[54,-86],[46,-60],[2,-50],[-28,-56]], HEAD = [[56,-98],[68,-116],[92,-118],[118,-92],[126,-70],[114,-58],[84,-62],[62,-78]];
export const LEAF = [[88,-130],[40,-124],[-40,-142],[-112,-184],[-176,-240],[-178,-248],[-170,-254],[-100,-268],[-10,-260],[62,-224],[102,-172],[104,-146]];
export function ant(x, y, k, color, { step = 0.2, flip = false, load, turn = 0 } = {}) {
  let s = ""; if (load) s += poly(LEAF, load) + line([[134,-60],[96,-146],[-120,-232]], color, 5) + [[62,-160,52,-214],[10,-180,-14,-240],[-44,-202,-72,-252],[40,-168,-8,-150],[-14,-190,-66,-178]].map(p => line([[p[0],p[1]],[p[2],p[3]]], color, 3)).join("");
  for (const [i, q] of [[30,-62,92,58,98],[8,-58,-6,56,94],[-14,-58,-104,66,112]].entries()) for (const side of [0, 1]) {
    const at = (step + (i + side) % 2 / 2) % 1, sw = Math.max(0, (at - .6) / .4), reach = at < .6 ? 46 * (.5 - at / .6) : 46 * (sw - .5), hx = q[0] + side * 6, hy = q[1], fx = q[2] + side * 20 + reach, fy = -3 - 20 * Math.sin(sw * Math.PI);
    const dx = fx - hx, dy = fy - hy, far = Math.min(Math.hypot(dx, dy), q[3] + q[4] - 1), al = (q[3] ** 2 - q[4] ** 2 + far * far) / (2 * far), up = Math.sqrt(Math.max(0, q[3] ** 2 - al * al)), ux = dx / far, uy = dy / far, f = q[2] < 30 ? -1 : 1, kx = hx + ux * al + uy * up * f, ky = hy + uy * al - ux * up * f;
    s += line([[hx, hy], [kx, ky]], color, 10) + line([[kx, ky], [fx, fy], [fx + 14, fy + 1]], color, 7); }
  s += poly(GAST, color) + poly(THO, color) + poly(HEAD, color) + line([[-72,-66],[-30,-64]], color, 9) + line([[44,-84],[66,-88]], color, 14) + line([[112,-66],[140,-56]], color, 7) + line([[110,-62],[128,-44]], color, 7) + line([[106,-100],[128,-138],[186,-142]], color, 6) + line([[108,-100],[140,-130],[194,-110]], color, 6);
  return `<g transform="translate(${x} ${y}) rotate(${turn}) scale(${flip ? -k : k} ${k})">${s}</g>`;
}
// Face of an ant from the front, centred on x,y, about s wide.
export const antFace = (x, y, s, ink = C.ink, eye = C.light) => `<g transform="translate(${x} ${y}) scale(${s / 60})">${poly([[-27,0],[-17,-13],[17,-13],[27,0],[20,16],[8,23],[-8,23],[-20,16]], ink)}${line([[-12,-10],[-20,-32],[-42,-38]], ink, 7)}${line([[12,-10],[20,-32],[42,-38]], ink, 7)}${line([[-10,18],[-5,34]], ink, 7)}${line([[10,18],[5,34]], ink, 7)}${poly([[-19,-3],[-9,-6],[-6,7],[-16,9]], eye)}${poly([[19,-3],[9,-6],[6,7],[16,9]], eye)}</g>`;
// The banded light: fills x,y,w,h (clipped) with a sun or moon at sx,sy of radius r, one band per colour from far to near.
export function light(x, y, w, h, sx, sy, r, bands = C.glow, grow = 0.42) { const id = "c" + Math.floor(rnd(0, 1e9)), n = bands.length;
  return `<clipPath id="${id}"><rect x="${x}" y="${y}" width="${w}" height="${h}"/></clipPath><g clip-path="url(#${id})"><rect x="${x}" y="${y}" width="${w}" height="${h}" fill="${bands[0]}"/>${bands.slice(1).map((c, i) => `<circle cx="${sx}" cy="${sy}" r="${r * (1 + (n - 2 - i) * grow)}" fill="${c}"/>`).join("")}</g>`; }
// A crooked ground or ceiling line across x..x+w around y; returns points. close(pts, toY) makes it a filled shape's points.
export function ridge(x, w, y, { steps = 7, rough = 8, slope = 0 } = {}) { const p = []; for (let i = 0; i <= steps; i++) p.push([x + w * (i + (i && i < steps ? rnd(-.3, .3) : 0)) / steps, y + slope * i / steps + rnd() * rough]); return p; }
export const close = (pts, toY) => pts.concat([[pts.at(-1)[0], toY], [pts[0][0], toY]]);
export const root = (x, y, len, color, lean = -.35) => { const p = [[x, y]]; let s = ""; for (let i = 0; i < 4; i++) { const q = [p[i][0] + lean * len * (i * .16), p[i][1] + len / 4]; p.push(q); s += line([p[i], q], color, Math.max(1, len * .09 * (1 - i * .27))); } return s; };
// Flat pictures in a 100 x 100 box: a = main colour, b = the cut-out or second colour, c = accent.
const n = s => s.split(" ").map(q => q.split(",").map(Number));
const I = {
  shop: (a, b, c) => poly(n("8,46 92,46 80,92 20,92"), a) + line(n("22,46 34,14 66,12 78,46"), a, 9) + poly(n("26,46 36,28 52,32 56,46"), c) + poly(n("52,46 60,26 76,36 76,46"), c) + line(n("20,62 80,62"), b, 5) + line(n("24,77 76,77"), b, 5),
  quests: (a, b, c) => poly(n("20,8 78,4 86,90 16,96"), a) + [28, 50, 72].map(y => poly([[28, y - 5], [38, y - 6], [39, y + 4], [29, y + 5]], c) + line([[46, y], [74, y - 2]], b, 6)).join(""),
  skills: (a, b, c) => line(n("50,96 50,56 24,34"), a, 12) + line(n("50,60 76,36"), a, 12) + line(n("50,64 50,20"), a, 9) + poly(n("4,34 14,12 38,16 34,40 16,44"), c) + poly(n("62,40 66,16 90,14 98,36 82,46"), c) + poly(n("36,22 50,0 64,22 50,32"), c),
  prestige: (a, b, c) => poly(n("2,94 26,50 40,42 60,40 74,50 98,94"), a) + poly(n("38,94 42,72 58,72 62,94"), b) + poly(n("50,0 57,14 72,14 61,24 66,38 50,30 34,38 39,24 28,14 43,14"), c),
  stash: (a, b, c) => poly(n("20,46 80,46 76,72 50,98 24,72"), a) + poly(n("10,28 28,14 72,14 90,28 88,46 12,46"), c) + poly(n("44,14 46,2 56,2 56,14"), c) + line(n("12,37 88,37"), b, 4),
  move: (a, b, c) => poly(n("50,2 68,22 57,22 57,43 78,43 78,32 98,50 78,68 78,57 57,57 57,78 68,78 50,98 32,78 43,78 43,57 22,57 22,68 2,50 22,32 22,43 43,43 43,22 32,22"), a),
  army: (a, b, c) => line(n("22,98 22,4"), a, 9) + poly(n("26,8 92,14 74,34 90,56 26,54"), c),
  sugar: (a, b, c) => poly(n("6,60 28,50 50,60 50,86 28,97 6,86"), a) + poly(n("50,60 72,50 94,60 94,86 72,97 50,86"), a) + poly(n("28,24 50,14 72,24 72,50 50,60 28,50"), a) + poly(n("50,34 72,24 72,50 50,60"), b) + poly(n("28,70 50,60 50,86 28,97"), b) + poly(n("72,70 94,60 94,86 72,97"), b),
  amber: (a, b, c) => poly(n("26,10 74,10 96,38 50,96 4,38"), a) + poly(n("26,10 50,38 4,38"), b) + poly(n("74,10 96,38 50,38"), b) + poly(n("50,96 34,38 66,38"), c),
  crown: (a, b, c) => poly(n("6,86 0,26 26,50 50,8 74,50 100,26 94,86"), a) + line(n("10,74 90,74"), b, 7),
  shovel: (a, b, c) => line(n("80,14 44,56"), a, 11) + line(n("66,2 96,28"), a, 11) + poly(n("30,44 58,70 46,92 8,96 10,58"), c),
  gift: (a, b, c) => poly(n("10,44 90,44 86,96 14,96"), a) + poly(n("4,26 96,26 96,44 4,44"), a) + poly(n("42,26 58,26 58,96 42,96"), c) + poly(n("50,26 22,20 26,4 44,8"), c) + poly(n("50,26 78,20 74,4 56,8"), c),
  worker: (a, b) => `<g transform="translate(50 54)">${antFace(0, 0, 92, a, b)}</g>`,
  jar: (a, b, c) => poly(n("22,18 78,18 78,30 90,42 88,94 12,94 10,42 22,30"), a) + poly(n("18,54 82,54 80,86 20,86"), c) + poly(n("16,6 84,6 84,18 16,18"), b === a ? c : a),
  pollen: (a, b, c) => [[30, 66], [68, 68], [50, 32]].map(([x, y]) => poly([[x - 24, y - 8], [x - 10, y - 24], [x + 12, y - 23], [x + 24, y - 6], [x + 16, y + 20], [x - 14, y + 22]], a) + poly([[x - 12, y - 10], [x + 2, y - 14], [x - 2, y]], c)).join(""),
  pebble: (a, b, c) => poly(n("4,84 12,50 40,40 62,60 58,88 20,92"), a) + poly(n("46,58 54,30 80,28 96,58 90,90 60,88"), c),
  kiln: (a, b, c) => poly(n("8,94 14,62 26,56 30,34 40,30 42,8 60,8 62,30 72,34 76,56 88,62 92,94"), a) + line(n("20,58 82,58"), b, 5) + line(n("32,33 70,33"), b, 5) + poly(n("38,94 40,74 50,66 60,74 62,94"), c),
  nest: (a, b, c) => poly(n("6,94 20,40 40,16 62,14 82,40 96,94"), a) + poly(n("36,94 38,66 62,66 64,94"), b) + line(n("20,44 82,44"), c, 7) + poly(n("62,14 62,-6 88,2 66,8"), c),
  toadstool: (a, b, c) => poly(n("36,50 64,50 70,96 30,96"), a) + poly(n("2,54 14,24 38,6 64,6 88,24 98,54"), c) + poly(n("28,24 42,20 44,34 30,38"), a) + poly(n("62,30 76,30 76,44 62,42"), a),
  granary: (a, b, c) => poly(n("16,50 84,50 78,96 22,96"), a) + poly(n("4,52 50,6 96,52"), c) + poly(n("42,96 42,70 58,70 58,96"), b),
  run: (a) => poly(n("4,12 34,12 60,50 34,88 4,88 30,50"), a) + poly(n("44,12 72,12 98,50 72,88 44,88 70,50"), a), clock: (a, b, c) => poly(n("30,4 70,4 96,30 96,70 70,96 30,96 4,70 4,30"), a) + line(n("50,20 50,52 72,64"), b, 9),
  spell: (a, b, c) => poly(n("56,0 18,56 46,56 38,100 84,38 54,38"), c), house: (a, b, c) => poly(n("2,94 24,48 40,38 60,38 76,48 98,94"), a) + poly(n("38,94 42,68 58,68 62,94"), c), close: a => poly(n("4,20 20,4 50,34 80,4 96,20 66,50 96,80 80,96 50,66 20,96 4,80 34,50"), a), lock: (a, b) => poly(n("14,44 86,44 82,96 18,96"), a) + line(n("30,46 30,16 70,16 70,46"), a, 11) + poly(n("44,60 56,60 56,80 44,80"), b),
};
export const icons = Object.keys(I);
export const icon = (name, x, y, s, a = C.light, b = C.ink, c = "#e78f42") => `<g transform="translate(${x} ${y}) scale(${s / 100})">${I[name](a, b, c)}</g>`;
// The game's own model of a building or queen, "building_mud_kiln" or "queen_thorn", inside a box, standing on its lower edge.
// Computers show it in a viewport, phones as a picture (docs/PICTURES.md); here always the picture, from .out/models.
export const model = (name, x, y, w, h = w, extra = "") => `<image href="/m/${name}.png" x="${x}" y="${y}" width="${w}" height="${h}" preserveAspectRatio="xMidYMax meet" ${extra}/>`;
export const svg = (w, h, body, backdrop) => ({ w, h, svg: `<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}">${backdrop ? `<image href="/backdrop.png" width="${w}" height="${h}" preserveAspectRatio="xMidYMid slice"/>` : ""}${body}</svg>` });
