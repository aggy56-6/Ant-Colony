import * as T from "three";
import { icons, BG } from "./icons.js";
import { INK } from "./kit.js";
const N = 1536, K = N / 512; // drawn at three times the size, then shrunk
const R = new T.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true, alpha: true });
R.setPixelRatio(1); R.shadowMap.enabled = true; R.shadowMap.type = T.PCFSoftShadowMap; R.setClearColor(0, 0);
const F = new T.WebGLRenderer({ antialias: false, preserveDrawingBuffer: true, alpha: true }); // for the flat colours: blended edges would look like extra pieces
F.setPixelRatio(1); F.setClearColor(0, 0);
const cv = (n = N) => { const c = document.createElement("canvas"); c.width = c.height = n; return c; };
const read = n => { const c = cv(n), x = c.getContext("2d", { willReadFrequently: true }); x.drawImage(F.domElement, 0, 0); return x.getImageData(0, 0, n, n).data; };
// Distance to the nearest set pixel, up to `max` (two passes, 5-7-11 chamfer).
function dist(set, n) {
  const d = new Float32Array(n * n).fill(1e6); for (let i = 0; i < d.length; i++) if (set[i]) d[i] = 0;
  const w = [[1, 0, 1], [0, 1, 1], [1, 1, 1.4142], [-1, 1, 1.4142], [2, 1, 2.236], [1, 2, 2.236], [-2, 1, 2.236], [-1, 2, 2.236]];
  const go = s => { for (let a = 0; a < n; a++) for (let b = 0; b < n; b++) { const y = s > 0 ? a : n - 1 - a, x = s > 0 ? b : n - 1 - b; let v = d[y * n + x];
    for (const [dx, dy, l] of w) { const X = x - dx * s, Y = y - dy * s; if (X >= 0 && Y >= 0 && X < n && Y < n) { const q = d[Y * n + X] + l; if (q < v) v = q; } } d[y * n + x] = v; } };
  go(1); go(-1); return d;
}
window.draw = name => {
  const spec = icons[name];
  if (spec.question) {
    const c = cv(512), g = c.getContext("2d"); g.fillStyle = BG[spec.bg]; g.fillRect(0, 0, 512, 512);
    g.strokeStyle = g.fillStyle = "#000"; g.lineWidth = 62; g.lineCap = "round"; g.lineJoin = "round";
    g.beginPath(); g.arc(256, 172, 78, Math.PI * 1.02, Math.PI * 2.2); g.bezierCurveTo(300, 252, 256, 254, 256, 312); g.stroke();
    g.beginPath(); g.arc(256, 402, 39, 0, 7); g.fill(); return c.toDataURL("image/png");
  }
  const scene = new T.Scene(), subject = spec.make();
  scene.add(subject); subject.updateMatrixWorld(true);
  const b = new T.Box3().setFromObject(subject), c = b.getCenter(new T.Vector3()), r = b.getSize(new T.Vector3()).length() / 2;
  const cam = new T.OrthographicCamera(-r, r, r, -r, 0.1, r * 20);
  const dir = new T.Vector3(...spec.dir).normalize(); cam.position.copy(c).addScaledVector(dir, r * 8); cam.lookAt(c); cam.updateMatrixWorld();
  const right = new T.Vector3().setFromMatrixColumn(cam.matrixWorld, 0), up = new T.Vector3().setFromMatrixColumn(cam.matrixWorld, 1);
  const sun = new T.DirectionalLight("#fff6e6", 2.7); sun.position.copy(c).addScaledVector(right, -r * 1.9).addScaledVector(up, r * 2.5).addScaledVector(dir, r * 2.7); sun.target.position.copy(c);
  sun.castShadow = true; sun.shadow.mapSize.set(2048, 2048); sun.shadow.radius = 5; sun.shadow.bias = -0.0006; sun.shadow.normalBias = 0.03; sun.shadow.intensity = 0.6;
  Object.assign(sun.shadow.camera, { left: -r * 1.2, right: r * 1.2, top: r * 1.2, bottom: -r * 1.2, near: 0.1, far: r * 10 });
  const sky = new T.HemisphereLight("#ffffff", "#d9b3a2", 2.15); scene.add(sun, sun.target, sky);
  // Flat colours that tell the pieces apart.
  const paint = on => subject.traverse(m => { if (!m.isMesh) return; if (on) { m.userData.mat = m.material; const i = m.userData.id; m.material = new T.ShaderMaterial({ side: m.material.side, vertexShader: "void main(){gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}", fragmentShader: `void main(){gl_FragColor=vec4(${(i % 255 + 1) / 255},${(Math.floor(i / 255) + 1) / 255},1.,1.);}` }); } else m.material = m.userData.mat; });
  const fit = 256;
  paint(true); F.setSize(fit, fit); F.render(scene, cam);
  // Smallest circle round the subject, then the camera is set so that circle fills the safe area.
  let px = read(fit), pts = []; for (let y = 0; y < fit; y++) for (let x = 0; x < fit; x++) if (px[(y * fit + x) * 4 + 3] > 127) pts.push([x + 0.5, y + 0.5]);
  let cx = fit / 2, cy = fit / 2, far = 0; for (let i = 0, k = 0.5; i < 4000; i++, k *= 0.998) { let f = pts[0]; far = 0; for (const p of pts) { const q = Math.hypot(p[0] - cx, p[1] - cy); if (q > far) { far = q; f = p; } } cx += (f[0] - cx) * k * 0.1; cy += (f[1] - cy) * k * 0.1; }
  // Wide or low subjects would hang at one side of that circle: move halfway to the middle of their outline.
  const ys = pts.map(q => q[1]), xs = pts.map(q => q[0]), mid = v => (v.reduce((a, b) => Math.min(a, b)) + v.reduce((a, b) => Math.max(a, b))) / 2;
  cx += (mid(xs) - cx) * 0.6; cy += (mid(ys) - cy) * 0.6; far = Math.max(...pts.map(q => Math.hypot(q[0] - cx, q[1] - cy)));
  const line = spec.line ?? 8, safe = (spec.radius ?? 219) - line, u = 2 * r / fit, half = (far + 1) * u * 256 / safe, ox = (cx - fit / 2) * u, oy = -(cy - fit / 2) * u;
  Object.assign(cam, { left: ox - half, right: ox + half, top: oy + half, bottom: oy - half }); cam.updateProjectionMatrix();
  F.setSize(N, N); F.render(scene, cam); const id = read(N); paint(false); R.setSize(N, N); R.render(scene, cam); const col = cv(), cx2 = col.getContext("2d"); cx2.drawImage(R.domElement, 0, 0);
  const n2 = N * N, inside = new Uint8Array(n2), edge = new Uint8Array(n2);
  for (let i = 0; i < n2; i++) inside[i] = id[i * 4 + 3] > 127;
  for (let i = 0; i < n2 - N; i++) if (inside[i]) for (const j of [i + 1, i + N]) if (inside[j] && (id[i * 4] !== id[j * 4] || id[i * 4 + 1] !== id[j * 4 + 1])) edge[i] = 1;
  const out = dist(inside, N), inn = dist(edge, N), cl = v => Math.max(0, Math.min(1, v));
  const ink = new T.Color(INK).convertLinearToSRGB(), I = [ink.r, ink.g, ink.b].map(v => v * 255);
  const ov = new ImageData(N, N), sh = new ImageData(N, N), thin = spec.thin ?? 1.9;
  for (let i = 0; i < n2; i++) { const a = inside[i] ? cl(thin * K - inn[i] + 0.5) : cl(line * K - out[i] + 0.5); ov.data.set([...I, a * 255], i * 4); sh.data.set([0, 0, 0, inside[i] || out[i] < line * K ? 255 : 0], i * 4); }
  const put = d => { const k = cv(); k.getContext("2d").putImageData(d, 0, 0); return k; };
  const done = cv(), g = done.getContext("2d"), bg = BG[spec.bg];
  g.fillStyle = bg; g.fillRect(0, 0, N, N);
  if (spec.bg === "veryhard") { // gold rim outside the safe circle
    g.fillStyle = "#ffc42e"; g.fillRect(0, 0, N, N);
    g.fillStyle = "#c77a12"; g.beginPath(); g.arc(N / 2, N / 2, 232 * K, 0, 7); g.fill();
    g.fillStyle = bg; g.beginPath(); g.arc(N / 2, N / 2, 227 * K, 0, 7); g.fill();
  }
  // soft shadow of the subject on the background, down and to the right
  if (spec.bg === "veryhard") { g.save(); g.beginPath(); g.arc(N / 2, N / 2, 227 * K, 0, 7); g.clip(); }
  g.globalAlpha = 0.2; g.filter = `blur(${5 * K}px)`; g.drawImage(put(sh), 7 * K, 10 * K); g.filter = "none"; g.globalAlpha = 1;
  if (spec.bg === "veryhard") g.restore();
  if (spec.halo) { const h = cv(), k = h.getContext("2d"); k.drawImage(put(sh), 0, 0); k.globalCompositeOperation = "source-in"; k.fillStyle = spec.halo; k.fillRect(0, 0, N, N);
    g.save(); g.beginPath(); g.arc(N / 2, N / 2, 227 * K, 0, 7); g.clip(); g.filter = `blur(${11 * K}px)`; g.drawImage(h, 0, 0); g.drawImage(h, 0, 0); g.restore(); }
  g.drawImage(col, 0, 0); g.drawImage(put(ov), 0, 0);
  const small = cv(512), s = small.getContext("2d"); s.imageSmoothingQuality = "high"; s.drawImage(done, 0, 0, 512, 512);
  return small.toDataURL("image/png");
};
window.names = Object.entries(icons).map(([n, i]) => [n, i.set]);
