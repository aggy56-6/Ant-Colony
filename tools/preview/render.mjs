// node tools/preview/render.mjs in.json out.png [--cols N] [--cell 420] [--view iso|front|top|side|x,y,z] [--single] [--sky #hex] [--look x,y,z] [--fov 35] [--ground 0] [--w 1280 --h 800] [--fog #hex,density] [--haze #hex,start,end] [--sun #hex,strength] [--tint #hex]
// Contact sheet of every model in the export (or one big shot with --single). Approximates Roblox's look; not exact lighting.
import { readFileSync, writeFileSync } from "node:fs";
import { createRequire } from "node:module";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
const here = dirname(fileURLToPath(import.meta.url));
const require = createRequire(import.meta.url);
let chromium;
for (const p of ["playwright", "/opt/node22/lib/node_modules/playwright"]) try { ({ chromium } = require(p)); break; } catch {}
const [, , input, output, ...rest] = process.argv;
const opt = { cols: 0, cell: 420, view: "iso", single: false, sky: "#bfd9ea", look: "", fov: 35 };
for (let i = 0; i < rest.length; i++) { const k = rest[i].slice(2); if (k === "single") opt.single = true; else opt[k] = rest[++i]; }
const data = JSON.parse(readFileSync(input, "utf8")).map(d => ({ ...d, parts: Object.values(d.parts), lights: Object.values(d.lights) })); // empty Lua tables arrive as {}
const three = readFileSync(join(here, "node_modules/three/build/three.module.min.js"), "utf8");
let core = ""; try { core = readFileSync(join(here, "node_modules/three/build/three.core.min.js"), "utf8"); } catch {}
const studs = readFileSync(join(here, "studs.js"), "utf8");
const html = `<!doctype html><meta charset="utf-8"><body style="margin:0;background:${opt.sky};font:600 15px sans-serif">
<script type="module">
import * as T from "http://preview/three.module.min.js";
const data = await (await fetch("http://preview/data.json")).json();
const opt = ${JSON.stringify(opt)};
const renderer = new T.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true });
renderer.shadowMap.enabled = true; renderer.shadowMap.type = T.PCFSoftShadowMap;
renderer.toneMapping = T.ACESFilmicToneMapping; renderer.toneMappingExposure = 1.15;
const wedge = (() => { const g = new T.BufferGeometry(); // Roblox wedge: slope rises toward +Z
  const A=[-.5,-.5,-.5],B=[.5,-.5,-.5],C=[-.5,-.5,.5],D=[.5,-.5,.5],E=[-.5,.5,.5],F=[.5,.5,.5];
  const tris=[A,B,C,B,D,C, C,D,E,D,F,E, A,E,B,B,E,F, A,C,E, B,F,D]; g.setAttribute("position", new T.Float32BufferAttribute(tris.flat(),3)); g.computeVertexNormals(); return g; })();
const geo = { block: new T.BoxGeometry(1,1,1), ball: new T.SphereGeometry(.5,24,16), egg: new T.SphereGeometry(.5,24,16),
  cylinder: new T.CylinderGeometry(.5,.5,1,24).rotateZ(Math.PI/2), wedge, cornerwedge: wedge };
const rough = { Metal:.35, DiamondPlate:.4, Foil:.25, Glass:.08, Ice:.2, Neon:1, SmoothPlastic:.55, Plastic:.6, Marble:.35, Granite:.6 };
${studs}
const studded = studKit(T);
function build(model, scene) {
  const box = new T.Box3();
  for (const p of model.parts) {
    const c = new T.Color().setRGB(p.c[0],p.c[1],p.c[2], T.SRGBColorSpace);
    const neon = p.mat === "Neon", glass = p.mat === "Glass" || p.mat === "ForceField";
    const mat = new T.MeshStandardMaterial({ color: c, roughness: rough[p.mat] ?? .85, metalness: p.mat==="Metal"||p.mat==="Foil"?.5:0,
      transparent: p.t>0||glass, opacity: 1-(glass?Math.max(p.t,.25):p.t), emissive: neon?c:new T.Color(0), emissiveIntensity: neon?1.1:0, side: p.s.includes("wedge")?T.DoubleSide:T.FrontSide });
    const m = new T.Mesh(...(p.u ? studded(p, mat) : [geo[p.s] ?? geo.block, mat]));
    const [x,y,z,a,b,cc,d,e,f,g,h,i] = p.m, o = p.o ?? [0,0,0];
    m.matrixAutoUpdate = false;
    m.matrix.set(a,b,cc,x,d,e,f,y,g,h,i,z,0,0,0,1).multiply(new T.Matrix4().makeTranslation(...o));
    if (p.s === "ball") { const k = Math.min(...p.z); m.matrix.scale(new T.Vector3(k,k,k)); }
    else if (p.s === "cylinder") { const k = Math.min(p.z[1],p.z[2]); m.matrix.scale(new T.Vector3(p.z[0],k,k)); }
    else m.matrix.scale(new T.Vector3(...p.z));
    m.castShadow = !p.ns; m.receiveShadow = true; m.matrixWorldNeedsUpdate = true; m.updateMatrixWorld(true);
    scene.add(m); box.expandByObject(m);
  }
  return box;
}
const cols = opt.single ? 1 : (+opt.cols || Math.ceil(Math.sqrt(data.length)));
const list = opt.single ? [{ name:"", parts: data.flatMap(d=>d.parts), lights: data.flatMap(d=>d.lights) }] : data;
const cell = opt.single ? +(opt.w ?? 1280) : +opt.cell, ch = opt.single ? +(opt.h ?? 800) : cell;
const rows = Math.ceil(list.length/cols);
const canvas = document.createElement("canvas"); canvas.width = cols*cell; canvas.height = rows*ch; document.body.append(canvas);
canvas.style.display = "block";
const ctx = canvas.getContext("2d"); renderer.setSize(cell, ch);
const views = { iso:[-1,.8,-1.25], front:[0,.25,-1], side:[-1,.2,0], top:[0,1,-.001], back:[1,.8,1.25] };
for (const [n, model] of list.entries()) {
  const scene = new T.Scene(); scene.background = new T.Color(opt.sky);
  const [ray, force] = (opt.sun ?? "#fff1d6,1").split(",");
  scene.add(opt.sun ? new T.HemisphereLight(ray, 0x6b4a25, 1.5 * force) : new T.HemisphereLight(0xdfefff, 0x6b5a45, 1.5));
  if (opt.fog) scene.fog = new T.FogExp2(opt.fog.split(",")[0], +opt.fog.split(",")[1]);
  if (opt.haze) scene.fog = new T.Fog(opt.haze.split(",")[0], +opt.haze.split(",")[1], +opt.haze.split(",")[2]);
  const box = build(model, scene); if (box.isEmpty()) box.set(new T.Vector3(-1,0,-1), new T.Vector3(1,1,1));
  const center = box.getCenter(new T.Vector3()), r = box.getBoundingSphere(new T.Sphere()).radius;
  const sun = new T.DirectionalLight(ray, 2.6 * force); sun.position.copy(center).add(new T.Vector3(-.6,1.2,-.5).multiplyScalar(r*3)); sun.target.position.copy(center);
  sun.castShadow = true; sun.shadow.mapSize.set(2048,2048); Object.assign(sun.shadow.camera,{left:-r*1.3,right:r*1.3,top:r*1.3,bottom:-r*1.3,near:.1,far:r*8}); sun.shadow.bias=-.0008; sun.shadow.normalBias=.03; scene.add(sun, sun.target);
  if (!opt.single) { const g = new T.Mesh(new T.PlaneGeometry(r*8,r*8).rotateX(-Math.PI/2), new T.MeshStandardMaterial({color:0x8fae6b,roughness:1})); g.position.y = opt.ground != null ? +opt.ground : Math.min(0,box.min.y)-.02; g.receiveShadow = true; scene.add(g); }
  for (const l of model.lights.slice(0,8)) { const p = new T.PointLight(new T.Color(...l.c), l.range*2, l.range*2); p.position.set(...l.p); scene.add(p); }
  const cam = new T.PerspectiveCamera(+opt.fov, cell/ch, +opt.near || .1, 6000);
  if (opt.look) { cam.position.set(...opt.view.split(",").map(Number)); cam.lookAt(...opt.look.split(",").map(Number)); }
  else { const v = new T.Vector3(...(views[opt.view] ?? opt.view.split(",").map(Number))).normalize(); cam.position.copy(center).add(v.multiplyScalar(r/Math.sin(+opt.fov*Math.PI/360)*(opt.single?.8:1.0))); cam.lookAt(center); }
  renderer.render(scene, cam);
  const x = (n%cols)*cell, y = Math.floor(n/cols)*ch; ctx.drawImage(renderer.domElement, x, y);
  if (opt.tint) { ctx.globalCompositeOperation = "multiply"; ctx.fillStyle = opt.tint; ctx.fillRect(x, y, cell, ch); ctx.globalCompositeOperation = "source-over"; }
  if (model.name) { ctx.font="600 15px sans-serif"; ctx.fillStyle="#0009"; ctx.fillRect(x,y+ch-24,cell,24); ctx.fillStyle="#fff"; ctx.fillText(model.name+"  ·  "+model.parts.length+" parts", x+8, y+ch-7); }
}
window.png = canvas.toDataURL("image/png");
</script>`;
const browser = await chromium.launch({ args: ["--use-gl=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"] });
const page = await browser.newPage();
page.on("pageerror", e => { console.error("page:", e.message); process.exit(1); }); page.on("console", m => m.type() === "error" && console.error(m.text()));
await page.route("http://preview/**", r => { const u = r.request().url();
  if (u.endsWith("data.json")) return r.fulfill({ json: data });
  if (u.endsWith("three.core.min.js")) return r.fulfill({ contentType: "text/javascript", body: core });
  if (u.endsWith("three.module.min.js")) return r.fulfill({ contentType: "text/javascript", body: three });
  return r.fulfill({ contentType: "text/html; charset=utf-8", body: html }); });
await page.goto("http://preview/");
await page.waitForFunction(() => window.png, null, { timeout: 240000 });
writeFileSync(output, Buffer.from((await page.evaluate(() => window.png)).split(",")[1], "base64"));
await browser.close();
