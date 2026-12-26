// Runs in the browser: Roblox UI layout (absolute rectangles) emitted as nested divs, plus three.js for ViewportFrames.
import * as T from "/three.module.min.js";
await document.fonts.load("20px Denk");
const stage = document.getElementById("stage");
const ctx = document.createElement("canvas").getContext("2d");
const arr = v => Array.isArray(v) ? v : [];
const find = (n, cls) => n.kids.find(k => k.class === cls);
const css = (c, a = 1) => `rgba(${c.map(x => Math.round(x * 255)).join(",")},${a})`;
const isGui = n => n.p.Size !== undefined && n.p.Position !== undefined;

// ---------------------------------------------------------------- text
const family = () => "Denk";
const ratios = {};
function em(fam) { // Roblox TextSize is the line height, CSS font-size is the em square
  if (!ratios[fam]) { ctx.font = `100px ${fam}`; const m = ctx.measureText("Ag"); ratios[fam] = 100 / (m.fontBoundingBoxAscent + m.fontBoundingBoxDescent); }
  return ratios[fam];
}
// U+E001 is the Premium symbol in Roblox fonts, U+E002 the Robux sign; no other font has them.
const stripped = p => (p.RichText ? p.Text.replace(/<[^>]*>/g, "") : p.Text).replaceAll("\ue002", "R$").replaceAll("\ue001", "\u25c8");
const widths = new Map();
function wide(text, size, fam) { // letters grow in step with the size, so each text is measured once
  const key = fam + text; let w = widths.get(key);
  if (w === undefined) { ctx.font = `${1000 * em(fam)}px ${fam}`; w = ctx.measureText(text).width / 1000; widths.set(key, w); }
  return w * size;
}
function measure(p, size, width) { // width of the longest line, height, number of lines
  const fam = family(p.FontFace);
  let w = 0, lines = 0;
  for (const para of stripped(p).split("\n")) {
    lines++;
    if (!p.TextWrapped || width === undefined) { w = Math.max(w, wide(para, size, fam)); continue; }
    let line = "";
    for (const word of para.split(" ")) {
      const next = line ? line + " " + word : word;
      if (line && wide(next, size, fam) > width + .5) { w = Math.max(w, wide(line, size, fam)); lines++; line = word; } else line = next;
    }
    w = Math.max(w, wide(line, size, fam));
  }
  return [w, lines * size * (p.LineHeight ?? 1), lines];
}
const longestWord = (p, size) => Math.max(...stripped(p).split(/\s/).map(x => wide(x, size, family(p.FontFace))));
function textSize(n, w, h, s) {
  const p = n.p;
  if (!p.TextScaled) return p.TextSize * s;
  const own = find(n, "UITextSizeConstraint"), limit = own?.p, fits = (size, w, h) => { const [tw, th] = measure({ ...p, TextWrapped: true }, size, w); return tw <= w && th <= h && longestWord(p, size) <= w; };
  if (own?.name === "Fit") { // the game works these out itself, see UI/TextFit
    for (let size = Math.floor(limit.MaxTextSize); size > 1; size--) if (fits(size * s, w * .96, h * .94)) return size * s;
    return s;
  }
  const max = Math.min(100, limit?.MaxTextSize ?? 100) * s, min = (limit?.MinTextSize ?? 1) * s;
  if (fits(max, w, h)) return max;
  let lo = min, hi = max;
  for (let i = 0; i < 12; i++) { const mid = (lo + hi) / 2; if (fits(mid, w, h)) lo = mid; else hi = mid; }
  return lo;
}

// ---------------------------------------------------------------- layout: fills n.box = [x, y, w, h] relative to the parent box
function ownScale(n, s) { return s * (find(n, "UIScale")?.p.Scale ?? 1); }
function baseSize(n, pw, ph, s) {
  const [sx, ox, sy, oy] = n.p.Size, k = find(n, "UIScale")?.p.Scale ?? 1;
  let w = (pw * sx + ox * s) * k, h = (ph * sy + oy * s) * k;
  const lim = find(n, "UISizeConstraint")?.p; if (lim) { const q = s * k; w = Math.min(Math.max(w, lim.MinSize[0] * q), lim.MaxSize[0] * q); h = Math.min(Math.max(h, lim.MinSize[1] * q), lim.MaxSize[1] * q); }
  const ar = find(n, "UIAspectRatioConstraint")?.p; if (ar) { if (w / h > ar.AspectRatio) w = h * ar.AspectRatio; else h = w / ar.AspectRatio; }
  return [w, h];
}
function layout(n, w, h, s) {
  // Sizes n (given its base size) and positions its children. Returns the final size after AutomaticSize.
  const q = ownScale(n, s), pad = find(n, "UIPadding")?.p;
  const pd = k => pad ? [pad["Padding" + k][0], pad["Padding" + k][1] * q] : [0, 0];
  const auto = n.p.AutomaticSize ?? "None", ax = auto.includes("X"), ay = auto.includes("Y");
  const [pt, pr, pb, pl] = ["Top", "Right", "Bottom", "Left"].map(pd);
  const px = pl[0] * w + pl[1], py = pt[0] * h + pt[1], pxe = pr[0] * w + pr[1], pye = pb[0] * h + pb[1];
  n.pad = [px, py, pxe, pye];
  let iw = Math.max(0, w - px - pxe), ih = Math.max(0, h - py - pye);
  const canvas = n.class === "ScrollingFrame";
  let content;
  const pass = () => { content = place(n, iw, ih, q, px, py); };
  if (canvas) {
    const cs = n.p.CanvasSize, ac = n.p.AutomaticCanvasSize;
    const bar = n.p.ScrollBarThickness * q, vw = w, vh = h;
    pass();
    let needY = Math.max(ac.includes("Y") ? content[1] + py + pye : 0, cs[2] * vh + cs[3] * q), needX = Math.max(ac.includes("X") ? content[0] + px + pxe : 0, cs[0] * vw + cs[1] * q);
    if (needY > vh + .5 && n.p.VerticalScrollBarInset !== "None") { iw -= bar; }
    iw = Math.max(iw, needX - px - pxe); if (!ac.includes("Y")) ih = Math.max(ih, needY - py - pye);
    pass();
    needY = Math.max(ac.includes("Y") ? content[1] + py + pye : 0, cs[2] * vh + cs[3] * q);
    n.canvas = [Math.max(vw, needX), Math.max(vh, needY), bar];
    return [w, h];
  }
  if (n.p.Text !== undefined && (ax || ay)) {
    const size = textSize(n, iw, ih, q), [tw, th] = measure(n.p, size, ax ? undefined : iw);
    if (ax) w = Math.max(w, tw + px + pxe); if (ay) h = Math.max(h, th + py + pye);
    iw = w - px - pxe; ih = h - py - pye;
  }
  pass();
  if (ax || ay) {
    if (ax) w = Math.max(w, content[0] + px + pxe); if (ay) h = Math.max(h, content[1] + py + pye);
    iw = Math.max(0, w - px - pxe); ih = Math.max(0, h - py - pye); pass();
  }
  return [w, h];
}
const alignF = { Left: 0, Center: .5, Right: 1, Top: 0, Bottom: 1 };
function place(n, iw, ih, q, px, py) {
  const kids = n.kids.filter(k => isGui(k) && k.p.Visible);
  const list = find(n, "UIListLayout")?.p, grid = find(n, "UIGridLayout")?.p;
  if (list || grid) kids.sort((a, b) => a.p.LayoutOrder - b.p.LayoutOrder);
  if (grid) {
    const [cx, cox, cy, coy] = grid.CellSize, cw = cx * iw + cox * q, ch = cy * ih + coy * q;
    const gx = grid.CellPadding[0] * iw + grid.CellPadding[1] * q, gy = grid.CellPadding[2] * ih + grid.CellPadding[3] * q;
    let per = Math.max(1, Math.floor((iw + gx + .01) / (cw + gx))); if (grid.FillDirectionMaxCells > 0) per = Math.min(per, grid.FillDirectionMaxCells);
    const rows = Math.ceil(kids.length / per), rowW = Math.min(per, kids.length) * (cw + gx) - gx;
    const x0 = (iw - rowW) * alignF[grid.HorizontalAlignment];
    kids.forEach((k, i) => { const c = find(k, "UIScale")?.p.Scale ?? 1; layout(k, cw * c, ch * c, q); k.box = [px + x0 + (i % per) * (cw + gx), py + Math.floor(i / per) * (ch + gy), cw * c, ch * c]; });
    return [Math.max(0, rowW), Math.max(0, rows * (ch + gy) - gy)];
  }
  if (list) {
    const horizontal = list.FillDirection === "Horizontal", gap = list.Padding[0] * (horizontal ? iw : ih) + list.Padding[1] * q;
    for (const k of kids) { const [w, h] = baseSize(k, iw, ih, q); k.box = [0, 0, ...layout(k, w, h, q)]; }
    const lines = [[]]; let run = 0;
    for (const k of kids) { const along = k.box[horizontal ? 2 : 3]; if (list.Wraps && lines.at(-1).length && run + along > (horizontal ? iw : ih) + .5) { lines.push([]); run = 0; } lines.at(-1).push(k); run += along + gap; }
    let cross = 0, longest = 0;
    for (const line of lines) {
      const total = line.reduce((t, k) => t + k.box[horizontal ? 2 : 3] + gap, -gap), thick = Math.max(0, ...line.map(k => k.box[horizontal ? 3 : 2]));
      longest = Math.max(longest, total);
      const room = horizontal ? iw : ih, spread = horizontal && list.HorizontalFlex === "SpaceBetween" && line.length > 1 ? (room - total) / (line.length - 1) : 0;
      let at = spread ? 0 : (room - total) * alignF[horizontal ? list.HorizontalAlignment : list.VerticalAlignment];
      for (const k of line) {
        const across = lines.length > 1 ? cross + (thick - k.box[horizontal ? 3 : 2]) * alignF[horizontal ? list.VerticalAlignment : list.HorizontalAlignment] : ((horizontal ? ih : iw) - k.box[horizontal ? 3 : 2]) * alignF[horizontal ? list.VerticalAlignment : list.HorizontalAlignment];
        k.box[horizontal ? 0 : 1] = (horizontal ? px : py) + at; k.box[horizontal ? 1 : 0] = (horizontal ? py : px) + across;
        at += k.box[horizontal ? 2 : 3] + gap + spread;
      }
      cross += thick + gap;
    }
    cross -= gap;
    return horizontal ? [Math.max(0, longest), Math.max(0, cross)] : [Math.max(0, cross), Math.max(0, longest)];
  }
  let ex = 0, ey = 0;
  for (const k of kids) {
    const [bw, bh] = baseSize(k, iw, ih, q), [w, h] = layout(k, bw, bh, q), [sx, ox, sy, oy] = k.p.Position, [a, b] = k.p.AnchorPoint;
    k.box = [px + sx * iw + ox * q - a * w, py + sy * ih + oy * q - b * h, w, h];
    ex = Math.max(ex, k.box[0] + w - px); ey = Math.max(ey, k.box[1] + h - py);
  }
  return [ex, ey];
}

// ---------------------------------------------------------------- viewports
const renderer = new T.WebGLRenderer({ antialias: true, alpha: true, preserveDrawingBuffer: true });
renderer.outputColorSpace = T.LinearSRGBColorSpace; // colours are used as-is, like a ViewportFrame
const wedge = (() => { const g = new T.BufferGeometry(), A=[-.5,-.5,-.5],B=[.5,-.5,-.5],C=[-.5,-.5,.5],D=[.5,-.5,.5],E=[-.5,.5,.5],F=[.5,.5,.5];
  g.setAttribute("position", new T.Float32BufferAttribute([A,B,C,B,D,C,C,D,E,D,F,E,A,E,B,B,E,F,A,C,E,B,F,D].flat(), 3)); g.computeVertexNormals(); return g; })();
const geo = { block: new T.BoxGeometry(1,1,1), ball: new T.SphereGeometry(.5,24,16), egg: new T.SphereGeometry(.5,24,16), cylinder: new T.CylinderGeometry(.5,.5,1,24).rotateZ(Math.PI/2), wedge };
const studded = studKit(T), shotCache = new Map();
function viewport(n, w, h) {
  const key = JSON.stringify([n.parts, n.camera, n.p.ImageColor3, Math.round(w), Math.round(h)]);
  if (shotCache.has(key)) return shotCache.get(key);
  const scene = new T.Scene(), amb = new T.Color(...n.p.Ambient), light = new T.Color(...n.p.LightColor);
  scene.add(new T.AmbientLight(amb, Math.PI)); const sun = new T.DirectionalLight(light, Math.PI * .45); sun.position.set(...n.p.LightDirection.map(v => -v * 100)); scene.add(sun);
  for (const p of arr(n.parts)) {
    const color = new T.Color(...p.c), mat = p.mat === "Neon" ? new T.MeshBasicMaterial({ color }) : new T.MeshLambertMaterial({ color });
    if (p.t > 0) { mat.transparent = true; mat.opacity = 1 - p.t; } mat.side = p.s === "wedge" ? T.DoubleSide : T.FrontSide;
    const m = new T.Mesh(...(p.u ? studded(p, mat) : [geo[p.s] ?? geo.block, mat])), [x,y,z,a,b,c,d,e,f,g,hh,i] = p.m; m.matrixAutoUpdate = false;
    m.matrix.set(a,b,c,x,d,e,f,y,g,hh,i,z,0,0,0,1).multiply(new T.Matrix4().makeTranslation(...(p.o ?? [0,0,0])));
    const k = p.s === "ball" ? Array(3).fill(Math.min(...p.z)) : p.s === "cylinder" ? [p.z[0], Math.min(p.z[1], p.z[2]), Math.min(p.z[1], p.z[2])] : p.z;
    m.matrix.scale(new T.Vector3(...k)); scene.add(m);
  }
  const cam = new T.PerspectiveCamera(n.camera.fov, w / h, .1, 5000), [x,y,z,a,b,c,d,e,f,g,hh,i] = n.camera.m;
  cam.matrixAutoUpdate = false; cam.matrix.set(a,b,c,x,d,e,f,y,g,hh,i,z,0,0,0,1); cam.updateMatrixWorld(true);
  renderer.setPixelRatio(window.sharpness ?? 2); renderer.setSize(Math.max(1, w), Math.max(1, h)); renderer.setClearColor(0, 0); renderer.render(scene, cam);
  const out = document.createElement("canvas"); out.width = renderer.domElement.width; out.height = renderer.domElement.height; const o = out.getContext("2d");
  o.drawImage(renderer.domElement, 0, 0);
  if (n.p.ImageColor3.some(v => v < .99)) { const copy = document.createElement("canvas"); copy.width = out.width; copy.height = out.height; copy.getContext("2d").drawImage(out, 0, 0);
    o.globalCompositeOperation = "multiply"; o.fillStyle = css(n.p.ImageColor3); o.fillRect(0, 0, out.width, out.height); o.globalCompositeOperation = "destination-in"; o.drawImage(copy, 0, 0); }
  const url = out.toDataURL(); shotCache.set(key, url); return url;
}

// ---------------------------------------------------------------- what a player could not read
// Roblox rounds letters to whole pixels under a UIScale, so text that only just fits here may lose a word there.
const LEGIBLE = [9.5, 9]; // real pixels, on a computer and on a phone, whose screen is finer
const cut = ([ax, ay, aw, ah], [bx, by, bw, bh]) => { const x = Math.max(ax, bx), y = Math.max(ay, by); return [x, y, Math.max(0, Math.min(ax + aw, bx + bw) - x), Math.max(0, Math.min(ay + ah, by + bh) - y)]; };
const area = r => r[2] * r[3];
function audit(gui, shot, say) {
  const things = [], screen = [0, 0, shot.width, shot.height];
  const walk = (n, x, y, s, clip, reach, path, seen, scrolled) => {
    const p = n.p, q = ownScale(n, s), box = [x + n.box[0], y + n.box[1], n.box[2], n.box[3]]; path += "/" + n.name;
    if (/^(Pattern|Bricks|Leaving|Burst|Twinkle|Strike)$/.test(n.name)) return;
    if (p.GroupTransparency) seen *= 1 - p.GroupTransparency;
    if (/Button$/.test(n.class) && p.Selectable !== false && shot.touch && !scrolled && Math.min(box[2], box[3]) < (path.startsWith("/Windows") ? 31.5 : 41.5)) say("small button", `${Math.round(box[2])}x${Math.round(box[3])}`, "", path);
    const thing = { n, path, clip: cut(box, clip), solid: seen * (1 - p.BackgroundTransparency) > .6, kin: [] };
    let shown = p.Text ? stripped(p) : ""; if (n.class === "TextBox" && !shown) shown = p.PlaceholderText;
    if (/[\p{L}\d]/u.test(shown) && seen * (1 - p.TextTransparency) > .1) {
      const t = { ...p, Text: shown, RichText: false }, [l, top, r, b] = n.pad, w = box[2] - l - r, h = box[3] - top - b, size = textSize(n, w, h, q), quote = JSON.stringify(shown);
      const [tw, th, lines] = measure(t, size, w), auto = p.AutomaticSize ?? "None", fit = find(n, "UITextSizeConstraint")?.name === "Fit";
      const word = longestWord(t, size);
      if (size < LEGIBLE[shot.touch ? 1 : 0]) say("tiny", `${size.toFixed(1)}px of ${(((find(n, "UITextSizeConstraint")?.p.MaxTextSize) ?? p.TextSize) * q).toFixed(0)}`, quote, path);
      if (!auto.includes("X") && !fit) {
        const [safeW, safeH] = measure(t, size, w * .96);
        if (p.TextWrapped) { if (word > w * .96) say("broken", `${word.toFixed(0)} of ${w.toFixed(0)}px`, quote, path); else if (!auto.includes("Y") && safeH > h * .94 + (lines === 1 && !p.TextScaled ? size * .1 : 0)) say("tall", `${safeH.toFixed(0)} of ${h.toFixed(0)}px`, quote, path); }
        else if (tw > w * .96) say(tw > w ? "cut" : "tight", `${tw.toFixed(0)} of ${w.toFixed(0)}px`, quote, path);
      }
      const at = [box[0] + l + (w - tw) * alignF[p.TextXAlignment], box[1] + top + (h - th) * alignF[p.TextYAlignment], tw, th];
      // the letters themselves are lower than their line
      at[1] += size * .16; at[3] -= size * .3; at[0] += 1; at[2] -= 2;
      const inside = cut(at, reach); // `reach` leaves out what can be scrolled into sight
      if (area(inside) < area(at) * .97) say(area(inside) === 0 ? "hidden" : "clipped", `${Math.round(100 - area(inside) / area(at) * 100)}%`, quote, path);
      thing.text = quote; thing.at = cut(at, clip); thing.whole = area(at); thing.turned = p.Rotation;
    }
    things.push(thing);
    const kids = n.kids.filter(k => isGui(k) && k.p.Visible && k.box).sort((a, b) => a.p.ZIndex - b.p.ZIndex), first = things.length;
    let [ox, oy] = [box[0], box[1]], within = clip, far = reach;
    if (n.class === "ScrollingFrame") {
      const [cw, ch] = n.canvas, sx = cw > box[2] + 1, sy = ch > box[3] + 1; within = cut(box, clip);
      far = [sx ? -1e6 : Math.max(far[0], box[0]), sy ? -1e6 : Math.max(far[1], box[1]), 0, 0]; far[2] = (sx ? 1e6 : Math.min(reach[0] + reach[2], box[0] + box[2])) - far[0]; far[3] = (sy ? 1e6 : Math.min(reach[1] + reach[3], box[1] + box[3])) - far[1];
      ox -= Math.max(0, Math.min(p.CanvasPosition[0], cw - box[2])); oy -= Math.max(0, Math.min(p.CanvasPosition[1], ch - box[3]));
      if (sx || sy) scrolled = true;
    } else if (p.ClipsDescendants) { within = cut(box, clip); far = cut(box, reach); }
    for (const k of kids) walk(k, ox, oy, q, within, far, path, seen, scrolled);
    for (let i = first; i < things.length; i++) things[i].kin.push(thing);
  };
  for (const k of gui.kids.filter(k => isGui(k) && k.p.Visible)) walk(k, 0, 0, ownScale(gui, 1), screen, screen, "/" + gui.name, 1, false);
  // things are in the order in which they are painted
  things.forEach((a, i) => {
    if (!a.text || area(a.at) < 1 || a.turned) return;
    let bare = 1; const over = [];
    for (let j = i + 1; j < things.length; j++) {
      const b = things[j]; if (b.kin.includes(a)) continue;
      if (b.solid) { const part = area(cut(a.at, b.clip)) / area(a.at); if (part > .02) { bare = Math.min(bare, 1 - part); if (part > .9) { bare = 0; break; } over.push(["under", part, b.path]); } }
      if (b.text && !b.turned) { const both = area(cut(a.at, b.at)); if (both > .04 * Math.min(area(a.at), area(b.at))) over.push(["over text", both / Math.min(area(a.at), area(b.at)), b.text]); }
    }
    if (bare > 0) for (const [what, part, by] of over.slice(0, 2)) say(what, `${Math.round(part * 100)}% ${by}`, a.text, a.path);
  });
}

// ---------------------------------------------------------------- drawing
function draw(n, parent, s) {
  const [x, y, w, h] = n.box, p = n.p, q = ownScale(n, s), el = document.createElement("div");
  el.className = "n"; el.style.cssText = `left:${x}px;top:${y}px;width:${w}px;height:${h}px;z-index:${p.ZIndex};isolation:isolate;`;
  if (p.Rotation) el.style.transform = `rotate(${p.Rotation}deg)`;
  if (p.GroupTransparency) el.style.opacity = 1 - p.GroupTransparency;
  const round = find(n, "UICorner")?.p.CornerRadius, radius = round ? Math.min(round[0] * Math.min(w, h) + round[1] * q, w / 2, h / 2) : 0;
  if (radius) el.style.borderRadius = radius + "px";
  const alpha = 1 - p.BackgroundTransparency, grad = find(n, "UIGradient")?.p;
  const paint = (grad, base, alpha) => { const tr = t => { const k = grad.Transparency; for (let i = 1; i < k.length; i++) if (t <= k[i][0]) { const f = (t - k[i-1][0]) / (k[i][0] - k[i-1][0] || 1); return k[i-1][1] + (k[i][1] - k[i-1][1]) * f; } return 0; };
      const times = [...new Set([...grad.Color.map(k => k[0]), ...grad.Transparency.map(k => k[0])])].sort((a, b) => a - b), col = t => { const k = grad.Color; for (let i = 1; i < k.length; i++) if (t <= k[i][0]) { const f = (t - k[i-1][0]) / (k[i][0] - k[i-1][0] || 1); return k[i-1][1].map((v, j) => v + (k[i][1][j] - v) * f); } return k.at(-1)[1]; };
      const [ox, oy] = grad.Offset ?? [0, 0], a = grad.Rotation * Math.PI / 180, shift = ox * Math.cos(a) + oy * Math.sin(a);
      return `linear-gradient(${grad.Rotation + 90}deg, ${times.map(t => css(col(t).map((v, i) => v * base[i]), alpha * (1 - tr(t))) + " " + (t + shift) * 100 + "%").join(",")})`; };
  if (alpha > 0) el.style.background = grad && grad.Enabled ? paint(grad, p.BackgroundColor3, alpha) : css(p.BackgroundColor3, alpha);
  const isText = p.Text !== undefined, strokes = n.kids.filter(k => k.class === "UIStroke" && k.p.Enabled);
  const border = strokes.find(k => !isText || k.p.ApplyStrokeMode === "Border"), rim = isText && strokes.find(k => k.p.ApplyStrokeMode === "Contextual");
  const glow = border && find(border, "UIGradient")?.p;
  if (glow) { const g = document.createElement("div"), T_ = border.p.Thickness * q; g.style.cssText = `position:absolute;inset:${-T_}px;border-radius:${radius + T_}px;padding:${T_}px;background:${paint(glow, border.p.Color, 1)};-webkit-mask:linear-gradient(#000 0 0) content-box,linear-gradient(#000 0 0);-webkit-mask-composite:xor;z-index:-1`; el.append(g); }
  else if (border && border.p.LineJoinMode === "Bevel" && !radius) { const g = document.createElement("div"), t = border.p.Thickness * q, W = w + 2 * t, H = h + 2 * t;
    g.style.cssText = `position:absolute;inset:${-t}px;z-index:-1;background:${css(border.p.Color, 1 - border.p.Transparency)};clip-path:polygon(evenodd,${[[t,0],[W-t,0],[W,t],[W,H-t],[W-t,H],[t,H],[0,H-t],[0,t],[t,0],[t,t],[t,H-t],[W-t,H-t],[W-t,t],[t,t],[t,0]].map(k => k.map(v => v + "px").join(" ")).join(",")})`; el.append(g); }
  else if (border && border.p.LineJoinMode !== "Round" && radius) { // as in Roblox: outside it stays a square with cut corners, whatever UICorner says
    const g = document.createElement("div"), t = border.p.Thickness * q, W = w + 2 * t, H = h + 2 * t, c = border.p.LineJoinMode === "Bevel" ? t : 0, R = radius;
    g.style.cssText = `position:absolute;inset:${-t}px;z-index:-1;background:${css(border.p.Color, 1 - border.p.Transparency)};clip-path:path(evenodd,"M${c} 0H${W-c}L${W} ${c}V${H-c}L${W-c} ${H}H${c}L0 ${H-c}V${c}ZM${t+R} ${t}H${W-t-R}A${R} ${R} 0 0 1 ${W-t} ${t+R}V${H-t-R}A${R} ${R} 0 0 1 ${W-t-R} ${H-t}H${t+R}A${R} ${R} 0 0 1 ${t} ${H-t-R}V${t+R}A${R} ${R} 0 0 1 ${t+R} ${t}Z")`; el.append(g); }
  else if (border) el.style.boxShadow = `0 0 0 ${border.p.Thickness * q}px ${css(border.p.Color, 1 - border.p.Transparency)}`;
  parent.append(el);
  if (n.class === "ViewportFrame" && n.camera && w > 1) { const img = new Image(); img.src = viewport(n, w, h); img.style.cssText = `width:100%;height:100%;border-radius:${radius}px;opacity:${1 - p.ImageTransparency}`; if (grad && grad.Enabled) img.style.webkitMaskImage = paint(grad, [1, 1, 1], 1); el.append(img); }
  const sheet = n.class === "ImageLabel" && /^rbxassetid:\/\/(\d{1,2})$/.exec(p.Image)?.[1]; // the sheets of tools/pictures
  if (sheet) { const [cw, ch] = p.ImageRectSize, k = Math.min(w / cw, h / ch), d = document.createElement("div");
    d.style.cssText = `position:absolute;left:${(w - cw * k) / 2}px;top:${(h - ch * k) / 2}px;width:${cw * k}px;height:${ch * k}px;background:url(/sheet_${sheet}.png) ${-p.ImageRectOffset[0] * k}px ${-p.ImageRectOffset[1] * k}px/${1024 * k}px;${Math.max(...p.ImageColor3) < .1 ? "filter:brightness(0)" : ""}`; el.append(d); }
  let shown = (p.Text ?? "").replaceAll("\ue002", "R$").replaceAll("\ue001", "\u25c8"), color = p.TextColor3;
  if (n.class === "TextBox" && !shown) { shown = p.PlaceholderText; color = p.PlaceholderColor3; }
  if (isText && shown) {
    const [l, t, r, b] = n.pad, size = textSize(n, w - l - r, h - t - b, q), fam = family(p.FontFace), d = document.createElement("div"); d.className = "t";
    d.style.cssText = `padding:${t}px ${r}px ${b}px ${l}px;font:${size * em(fam)}px/${size * (p.LineHeight ?? 1)}px ${fam};color:${css(color, 1 - p.TextTransparency)};justify-content:${{ Left: "flex-start", Center: "center", Right: "flex-end" }[p.TextXAlignment]};align-items:${{ Top: "flex-start", Center: "center", Bottom: "flex-end" }[p.TextYAlignment]};text-align:${p.TextXAlignment.toLowerCase()}`;
    const span = document.createElement("span"); span.style.cssText = `max-width:100%;${p.TextWrapped || p.TextScaled ? "white-space:pre-wrap;" : p.TextTruncate === "AtEnd" ? "overflow:hidden;text-overflow:ellipsis;margin:-8px;padding:8px;max-width:calc(100% + 16px);" : ""}`;
    if (p.RichText) span.innerHTML = shown.replace(/<font color="([^"]+)">/g, '<span style="color:$1">').replace(/<\/font>/g, "</span>"); else span.textContent = shown;
    if (rim) span.style.webkitTextStroke = `${rim.p.Thickness * 2 * q}px ${css(rim.p.Color, (1 - rim.p.Transparency) * (1 - p.TextTransparency))}`, span.style.paintOrder = "stroke fill";
    if (grad && grad.Enabled) { // the outline keeps its colour, only the letters take the gradient
      const top = d.cloneNode(true), s2 = top.firstChild ?? span.cloneNode(true); if (!top.firstChild) top.append(s2);
      s2.style.webkitTextStroke = ""; top.style.color = "transparent"; s2.style.backgroundImage = paint(grad, color, 1); s2.style.webkitBackgroundClip = "text"; s2.style.backgroundClip = "text";
      d.append(span); el.append(d); el.append(top); }
    else { d.append(span); el.append(d); }
  }
  let into = el;
  if (n.class === "ScrollingFrame") { el.style.overflow = "hidden"; const [cw, ch, bar] = n.canvas, ox = Math.max(0, Math.min(p.CanvasPosition[0], cw - w)), oy = Math.max(0, Math.min(p.CanvasPosition[1], ch - h)); into = document.createElement("div"); into.style.cssText = `position:absolute;left:${-ox}px;top:${-oy}px;width:${cw}px;height:${ch}px`; el.append(into);
    if (ch > h + 1 && bar) { const b = document.createElement("div"); b.style.cssText = `position:absolute;right:0;width:${bar}px;border-radius:${bar}px;top:${oy / ch * h}px;height:${h * h / ch}px;background:${css(p.ScrollBarImageColor3)}`; el.append(b); } }
  else if (p.ClipsDescendants) el.style.overflow = "hidden";
  for (const k of n.kids) if (isGui(k) && k.p.Visible) draw(k, into, q);
  if (n.class === "CanvasGroup" && grad && grad.Enabled && !grad.Rotation) tint(el, grad, w);
}
// The gradient of a CanvasGroup multiplies the finished picture of its children: one tinted copy per run of one colour.
function tint(el, grad, w) {
  const at = t => { t = Math.max(0, Math.min(1, t - (grad.Offset?.[0] ?? 0))); const k = grad.Color; for (let i = 1; i < k.length; i++) if (t <= k[i][0]) { const f = (t - k[i-1][0]) / (k[i][0] - k[i-1][0] || 1); return k[i-1][1].map((v, j) => v + (k[i][1][j] - v) * f); } return k.at(-1)[1]; };
  const runs = []; for (let x = 0; x < Math.ceil(w); x++) { const c = at((x + .5) / w).map(v => v.toFixed(3)).join(" "); if (runs.at(-1)?.c === c) runs.at(-1).to = x + 1; else runs.push({ c, from: x, to: x + 1 }); }
  const kids = [...el.childNodes]; el.replaceChildren(); el.style.background = "none";
  for (const { c, from, to } of runs) {
    const id = "tint" + tint.n++, [r, g, b] = c.split(" "), copy = document.createElement("div");
    copy.innerHTML = `<svg width="0" height="0" style="position:absolute"><filter id="${id}" x="0" y="0" width="100%" height="100%" color-interpolation-filters="sRGB"><feColorMatrix values="${r} 0 0 0 0 0 ${g} 0 0 0 0 0 ${b} 0 0 0 0 0 1 0"/></filter></svg>`;
    copy.style.cssText = `position:absolute;inset:0;filter:url(#${id});clip-path:inset(0 ${w - to}px 0 ${from}px)`;
    copy.append(...kids.map(k => k.cloneNode(true))); el.append(copy);
  }
}
tint.n = 0;
function fix(n) { n.kids = arr(n.kids); n.kids.forEach(fix); }
window.draw = async (shot, check) => {
  stage.innerHTML = ""; stage.style.width = shot.width + "px"; stage.style.height = shot.height + "px";
  // the Instinct Tree is dragged and zoomed by the player
  const found = [], say = (kind, much, text, path) => { if (!path.includes("/Ground/") || kind === "cut") found.push({ kind, much, text, path }); };
  for (const gui of arr(shot.guis).sort((a, b) => a.p.DisplayOrder - b.p.DisplayOrder)) {
    if (gui.p.Enabled === false) continue;
    fix(gui); gui.p.Position = [0,0,0,0]; gui.p.Size = [1,0,1,0]; gui.p.AutomaticSize = "None"; gui.p.BackgroundTransparency = 1; gui.p.ZIndex = gui.p.DisplayOrder; gui.p.Visible = true;
    layout(gui, shot.width, shot.height, 1); gui.box = [0, 0, shot.width, shot.height]; audit(gui, shot, say); if (!check) draw(gui, stage, 1);
  }
  await Promise.all([...stage.querySelectorAll("img")].map(i => i.decode().catch(() => {})));
  return found;
};
