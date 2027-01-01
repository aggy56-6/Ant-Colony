// The cut Amber and its glints, for icons.mjs and compose.mjs.
const INK = "#160d12";
// a cut Amber like the one on the wallet, k times 100 px wide
export const gem = (x, y, k, turn, line = INK, w = 9) => { const p = (pts, c) => `<polygon points="${pts}" fill="${c}"/>`, all = "-52,-46 -26,-66 28,-66 54,-44 60,-6 4,66 -8,66 -60,-8"; return `<g transform="translate(${x} ${y}) rotate(${turn}) scale(${k * 1.32} ${k})">` + `<polygon points="${all}" fill="${line}" stroke="${line}" stroke-width="${w}" stroke-linejoin="miter"/>`
  + p(all, "#f58a0c") + p("-52,-46 -26,-66 -30,-14 -60,-8", "#ffbe2e") + p("-26,-66 28,-66 26,-16 -30,-14", "#ffe066") + p("28,-66 54,-44 60,-6 26,-16", "#ffab1c") + p("-60,-8 -30,-14 -8,66", "#ff9a12") + p("-30,-14 26,-16 4,66 -8,66", "#ffb526") + p("26,-16 60,-6 4,66", "#d9640a") + p("-18,-58 6,-58 2,-24 -20,-23", "#fff3b8") + "</g>"; };
export const spark = (x, y, r) => `<polygon points="${[[0, -1], [.2, -.2], [1, 0], [.2, .2], [0, 1], [-.2, .2], [-1, 0], [-.2, -.2]].map(([a, b]) => `${x + a * r},${y + b * r}`).join(" ")}" fill="#fff"/>`;
