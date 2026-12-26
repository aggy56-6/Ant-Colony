// Everything in the kit on one page.
import { C, svg, slab, cutText, say, ant, antFace, light, icon, icons, close, poly, ridge, root } from "./kit.mjs";
export const shots = { sheet: () => svg(1400, 900, `<rect width="1400" height="900" fill="#3a2a24"/>` +
  cutText("ABCDEFGHIJKLMNOPQRS", 30, 40, 60, { lip: C.clay, edge: C.ink }) + cutText("TUVWXYZ 0123456789", 30, 130, 60, { lip: C.clay, edge: C.ink }) + cutText("+-/:%.,!?&#>*' 1.28M SELL", 30, 220, 60, { lip: C.clay, edge: C.ink, lit: .6 }) +
  icons.map((n, i) => icon(n, 30 + (i % 13) * 100, 320 + Math.floor(i / 13) * 100, 76)).join("") +
  light(30, 640, 600, 230, 560, 700, 80) + poly(close(ridge(30, 600, 840), 880), C.ink) + ant(280, 838, .5, C.ink, { load: C.rust }) + root(100, 640, 60, C.ink) +
  slab(660, 650, 300, 90, { fill: C.light, lip: C.clay, edge: C.ink }) + slab(660, 770, 300, 90, { fill: C.ink, lip: C.rim }) + antFace(1040, 760, 120, C.light, C.ink) +
  ["Denk One", "Oswald", "Sarpanch", "Roboto Condensed"].map((f, i) => say("Mud Kiln 11.8K Sugar", 1130, 670 + i * 50, 26, { face: f })).join("")) };
