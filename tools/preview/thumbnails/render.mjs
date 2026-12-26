// node render.mjs <shot> [samples] [scale]   Renders a shot from shots.mjs to .out/thumbs/<shot>.png, plus <shot>.<group>.png cut-outs.
// Each sample jitters camera, sun and one random sky light, all with shadows; averaging them gives soft shadows,
// ambient occlusion, depth of field and antialiasing without a path tracer.
import { readFileSync, writeFileSync, mkdirSync } from "node:fs";
import { createRequire } from "node:module";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { shots } from "./shots.mjs";
const here = dirname(fileURLToPath(import.meta.url)), root = join(here, "../../.."), require = createRequire(import.meta.url);
let chromium;
for (const p of ["playwright", "/opt/node22/lib/node_modules/playwright"]) try { ({ chromium } = require(p)); break; } catch {}
const [, , name, samples = "10", scale = ".5"] = process.argv;
const shot = { size: [1920, 1080], ...shots[name] };
const W = Math.round(shot.size[0] * scale), H = Math.round(shot.size[1] * scale);
const data = JSON.parse(readFileSync(join(root, `.out/thumbs/${shot.set}.json`), "utf8")).filter(d => !shot.omit?.includes(d.name)).map(d => ({ ...d, parts: Object.values(d.parts), lights: Object.values(d.lights) }));
const lib = f => readFileSync(join(here, "../node_modules/three/build", f), "utf8");

async function main() {
  const T = await import("http://preview/three.module.min.js");
  const { data, shot, W, H, N } = await (await fetch("http://preview/data.json")).json();
  const V = a => new T.Vector3(...a), col = c => new T.Color(c);
  const r = new T.WebGLRenderer({ antialias: false, alpha: true });
  r.setSize(W, H); r.shadowMap.enabled = true; r.shadowMap.type = T.PCFShadowMap; r.toneMapping = T.NoToneMapping;
  const scene = new T.Scene();
  // sky gradient, also used for reflections
  const sky = new T.Mesh(new T.SphereGeometry(4000, 32, 32), new T.ShaderMaterial({ side: T.BackSide, depthWrite: false, fog: false,
    uniforms: { a: { value: col(shot.sky[0]) }, b: { value: col(shot.sky[1]) }, c: { value: col(shot.sky[2] ?? shot.sky[1]) } },
    vertexShader: "varying vec3 d; void main(){ d=normalize(position); gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.); }",
    fragmentShader: "varying vec3 d; uniform vec3 a,b,c; void main(){ float h=normalize(d).y; vec3 k=mix(b,a,smoothstep(.0,.55,h)); k=mix(c,k,smoothstep(-.02,.16,h)); gl_FragColor=vec4(k,1.);} " }));
  const envScene = new T.Scene(); envScene.add(sky.clone());
  const box = new T.Mesh(new T.SphereGeometry(500, 16, 16), new T.MeshBasicMaterial({ color: new T.Color(14, 13, 11) })); box.position.set(-1200, 2600, -1500); envScene.add(box);
  const env = new T.PMREMGenerator(r).fromScene(envScene, 0.01).texture;
  scene.environment = env; scene.environmentIntensity = shot.env ?? .2; scene.add(sky);
  if (shot.fog) scene.fog = new T.Fog(col(shot.fog[0]), shot.fog[1], shot.fog[2]);

  const wedge = (() => { const g = new T.BufferGeometry(), A=[-.5,-.5,-.5],B=[.5,-.5,-.5],C=[-.5,-.5,.5],D=[.5,-.5,.5],E=[-.5,.5,.5],F=[.5,.5,.5];
    g.setAttribute("position", new T.Float32BufferAttribute([A,B,C,B,D,C, C,D,E,D,F,E, A,E,B,B,E,F, A,C,E, B,F,D].flat(), 3)); g.computeVertexNormals(); return g; })();
  const geo = { block: new T.BoxGeometry(1,1,1), ball: new T.SphereGeometry(.5,48,32), egg: new T.SphereGeometry(.5,56,36), cylinder: new T.CylinderGeometry(.5,.5,1,72).rotateZ(Math.PI/2), wedge, cornerwedge: wedge };
  const small = new T.SphereGeometry(.5,14,10);
  const rough = { Metal:.28, Foil:.25, Glass:.08, Ice:.2, Neon:1, SmoothPlastic:.42, Plastic:.5, Marble:.3 };
  const batches = new Map(), byGroup = {};
  for (const item of data) for (const p of item.parts) {
    const s = p.s in geo ? p.s : "block", big = Math.max(...p.z), flat = s === "egg" && item.name === "grass";
    const key = [item.name, s, p.mat, p.t.toFixed(2), !!p.ns, flat].join("|");
    if (!batches.has(key)) batches.set(key, { item: item.name, s, p, flat, list: [] });
    batches.get(key).list.push(p);
  }
  const mat4 = (p, grow) => {
    const [x,y,z,a,b,c,d,e,f,g,h,i] = p.m, m = new T.Matrix4().set(a,b,c,x,d,e,f,y,g,h,i,z,0,0,0,1);
    if (p.o) m.multiply(new T.Matrix4().makeTranslation(...p.o));
    let z3 = p.z; if (p.s === "ball") z3 = Array(3).fill(Math.min(...p.z)); if (p.s === "cylinder") { const k = Math.min(p.z[1], p.z[2]); z3 = [p.z[0], k, k]; }
    return m.scale(new T.Vector3(...z3.map(v => v + grow)));
  };
  const outlines = [];
  for (const { item, s, p, flat, list } of batches.values()) {
    const neon = p.mat === "Neon", glass = p.mat === "Glass" || p.mat === "ForceField", rim = (shot.rim ?? {})[item] ?? (item === "ground" || p.mat === "Fabric" ? null : (shot.rim ?? {})["*"]);
    const m = neon ? new T.MeshBasicMaterial({ color: item === "sky" ? new T.Color(...(shot.cloud ?? [1.02,1.02,1.04])) : new T.Color(1.25,1.25,1.25), fog: false })
      : new T.MeshPhysicalMaterial({ roughness: rough[p.mat] ?? .8, metalness: p.mat === "Metal" || p.mat === "Foil" ? .35 : 0, transparent: p.t > 0 || glass, opacity: 1 - (glass ? Math.max(p.t, .25) : p.t),
        clearcoat: p.mat === "SmoothPlastic" ? .15 : 0, clearcoatRoughness: .25, side: s.includes("wedge") ? T.DoubleSide : T.FrontSide });
    if (!neon && item === "sky") m.fog = false;
    if (!neon) m.onBeforeCompile = sh => { if (rim) { sh.uniforms.rimC = { value: col(rim[0]).multiplyScalar(rim[1]) };
      sh.fragmentShader = "uniform vec3 rimC;\n" + sh.fragmentShader.replace("#include <opaque_fragment>",
        "float rf=pow(1.-saturate(dot(normalize(vViewPosition),normal)),2.6); vec3 upv=(viewMatrix*vec4(0.,1.,0.,0.)).xyz; outgoingLight+=rimC*rf*smoothstep(-.35,.6,dot(normal,upv));\n#include <opaque_fragment>"); }
      if (s === "block") { // light rolls over the edges of a block as if they were rounded
        sh.vertexShader = "varying vec3 bP,bS,bN; varying mat3 bM;\n" + sh.vertexShader.replace("#include <begin_vertex>", "#include <begin_vertex>\nmat3 iq=mat3(instanceMatrix); bS=vec3(length(iq[0]),length(iq[1]),length(iq[2])); bP=position*bS; bN=normal; bM=normalMatrix*mat3(iq[0]/bS.x,iq[1]/bS.y,iq[2]/bS.z);");
        sh.fragmentShader = "varying vec3 bP,bS,bN; varying mat3 bM;\n" + sh.fragmentShader.replace("#include <normal_fragment_maps>", "#include <normal_fragment_maps>\n{ vec3 fn=step(.5,abs(bN)); float w=min(.45,.16*min(bS.x,min(bS.y,bS.z))); vec3 q=clamp(1.-(bS*.5-abs(bP))/w,0.,1.); q=q*q*sign(bP)*(1.-fn)*.85; normal=normalize(bM*(bN+q)); }"); } };
    m.customProgramCacheKey = () => (rim ? "r" : "") + (s === "block" ? "b" : "");
    const mesh = new T.InstancedMesh(flat ? small : geo[s], m, list.length);
    list.forEach((q, i) => { mesh.setMatrixAt(i, mat4(q, 0)); mesh.setColorAt(i, new T.Color().setRGB(...q.c, T.SRGBColorSpace)); });
    mesh.castShadow = !neon && item !== "ground" && item !== "sky" && !(p.ns && list.length > 400); mesh.receiveShadow = true; mesh.frustumCulled = false; scene.add(mesh);
    mesh.userData = { item }; (byGroup[item] ??= []).push(mesh);
    const o = (shot.outline ?? {})[item];
    if (o && p.t < .3 && !neon) { const om = new T.InstancedMesh(geo[s], new T.MeshBasicMaterial({ color: col(o[1] ?? "#1a1014"), side: T.BackSide }), list.length);
      list.forEach((q, i) => om.setMatrixAt(i, mat4(q, o[0] * 2))); om.frustumCulled = false; om.userData = { item, outline: true }; scene.add(om); (byGroup[item] ??= []).push(om); }
  }
  const S = shot.span ?? 60, aim = V(shot.focus ?? shot.look);
  const light = (size) => { const l = new T.DirectionalLight(0xffffff, 1); l.castShadow = true; l.shadow.mapSize.set(size, size); Object.assign(l.shadow.camera, { left:-S, right:S, top:S, bottom:-S, near:1, far:S*8 }); l.shadow.bias = -.0006; l.shadow.normalBias = S * .0009; l.target.position.copy(aim); scene.add(l, l.target); return l; };
  const sun = light(2048), dome = light(1024), sunDir = V(shot.sun).normalize();
  sun.color = col(shot.sunColor ?? "#fff0d0"); sun.intensity = shot.sunPower ?? 3.1; dome.color = col(shot.fill ?? "#cfe6ff"); dome.intensity = shot.fillPower ?? 1.9;
  const front = new T.DirectionalLight(col(shot.frontColor ?? "#ffffff"), shot.front ?? .75); front.position.copy(V(shot.eye)); front.target = sun.target; scene.add(front);
  for (const q of shot.lights ?? []) { const l = new T.PointLight(col(q[1]), q[2], q[3], 1.4); l.position.copy(V(q[0])); scene.add(l); }
  const cam = new T.PerspectiveCamera(shot.fov ?? 35, W / H, .5, 9000), eye = V(shot.eye), look = V(shot.look);
  const rt = new T.WebGLRenderTarget(W, H, { type: T.FloatType }), buf = new Float32Array(W * H * 4), acc = new Float32Array(W * H * 3);
  const cut = shot.cut ?? [], maskAcc = Object.fromEntries(cut.map(c => [c, new Float32Array(W * H)]));
  const h = (i, b) => { let f = 1, x = 0; for (i++; i > 0; i = Math.floor(i / b)) { f /= b; x += f * (i % b); } return x; };
  const black = new T.MeshBasicMaterial({ color: 0, fog: false }), white = new T.MeshBasicMaterial({ color: 0xffffff, fog: false });
  for (let n = 0; n < N; n++) {
    cam.position.copy(eye); cam.lookAt(look); cam.updateMatrixWorld();
    if (shot.aperture) { const a = h(n, 2) * 6.283, q = Math.sqrt(h(n, 3)) * shot.aperture, X = new T.Vector3().setFromMatrixColumn(cam.matrixWorld, 0), Y = new T.Vector3().setFromMatrixColumn(cam.matrixWorld, 1);
      const fd = shot.focus ? aim.clone().sub(eye).dot(cam.getWorldDirection(new T.Vector3())) : eye.distanceTo(look), c = eye.clone().add(cam.getWorldDirection(new T.Vector3()).multiplyScalar(fd));
      cam.position.addScaledVector(X, Math.cos(a) * q).addScaledVector(Y, Math.sin(a) * q); cam.lookAt(c); }
    cam.setViewOffset(W, H, h(n, 5) - .5 + (shot.shift?.[0] ?? 0) * W, h(n, 7) - .5 + (shot.shift?.[1] ?? 0) * H, W, H);
    sun.position.copy(aim).addScaledVector(sunDir.clone().add(new T.Vector3(h(n,2)-.5, h(n,3)-.5, h(n,5)-.5).multiplyScalar(.13)).normalize(), S * 4);
    const a = h(n, 3) * 6.283, u = Math.sqrt(h(n, 2)) * .97; dome.position.copy(aim).add(new T.Vector3(Math.cos(a) * u, Math.sqrt(1 - u * u) + .08, Math.sin(a) * u).multiplyScalar(S * 4));
    r.setRenderTarget(rt); r.setClearColor(0, 1); r.clear(); r.render(scene, cam); r.readRenderTargetPixels(rt, 0, 0, W, H, buf);
    for (let i = 0, j = 0; i < buf.length; i += 4, j += 3) { acc[j] += Math.min(buf[i], 6); acc[j+1] += Math.min(buf[i+1], 6); acc[j+2] += Math.min(buf[i+2], 6); }
    if (cut.length) { r.shadowMap.enabled = false; for (const c of cut) { const keep = [];
        scene.traverse(o => { if (o.isMesh) { keep.push([o, o.material, o.instanceColor, o.visible]); if (o === sky) o.visible = false; const on = o.userData.item === c; const side = o.material.side;
          o.material = on ? white : black; o.instanceColor = null; if (o.userData.outline) { o.material = o.material.clone(); o.material.side = side; } } });
        r.render(scene, cam); r.readRenderTargetPixels(rt, 0, 0, W, H, buf); const ma = maskAcc[c]; for (let i = 0; i < ma.length; i++) ma[i] += buf[i * 4];
        for (const [o, m, ic, v] of keep) { o.material = m; o.instanceColor = ic; o.visible = v; } } r.shadowMap.enabled = true; }
  }
  const gain = (shot.exposure ?? 1) / N, sat = shot.sat ?? 1.18, enc = v => v <= .0031308 ? v * 12.92 : 1.055 * Math.pow(v, 1 / 2.4) - .055;
  const shoulder = v => v < .6 ? v : .6 + .4 * (1 - Math.exp(-(v - .6) / .4));
  const paint = mask => { const c = document.createElement("canvas"); c.width = W; c.height = H; const x = c.getContext("2d"), im = x.createImageData(W, H);
    for (let y = 0; y < H; y++) for (let k = 0; k < W; k++) { const s = ((H - 1 - y) * W + k), o = (y * W + k) * 4; let R = acc[s*3] * gain, G = acc[s*3+1] * gain, B = acc[s*3+2] * gain; const L = .3*R + .59*G + .11*B;
      R = L + (R - L) * sat; G = L + (G - L) * sat; B = L + (B - L) * sat;
      im.data[o] = 255 * enc(shoulder(Math.max(0, R))); im.data[o+1] = 255 * enc(shoulder(Math.max(0, G))); im.data[o+2] = 255 * enc(shoulder(Math.max(0, B))); im.data[o+3] = mask ? 255 * Math.min(1, mask[s] / N) : 255; }
    x.putImageData(im, 0, 0); return c.toDataURL("image/png"); };
  window.done = { "": paint(null), ...Object.fromEntries(cut.map(c => ["." + c, paint(maskAcc[c])])) };
}
const browser = await chromium.launch({ args: ["--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"] });
const page = await browser.newPage();
let bad; page.on("pageerror", e => { bad = e; console.error("page:", e.message); }); page.on("console", m => m.type() === "error" && console.error(m.text()));
await page.route("http://preview/**", q => { const u = q.request().url(), js = f => q.fulfill({ contentType: "text/javascript", body: lib(f) });
  if (u.endsWith("data.json")) return q.fulfill({ json: { data, shot, W, H, N: +samples } });
  if (u.endsWith("three.core.min.js")) return js("three.core.min.js");
  if (u.endsWith("three.module.min.js")) return js("three.module.min.js");
  return q.fulfill({ contentType: "text/html", body: `<!doctype html><body><script type="module">(${main})().catch(e=>{window.done={error:e.stack}})</script>` }); });
const t0 = Date.now();
await page.goto("http://preview/"); await page.waitForFunction(() => window.done, null, { timeout: 280000 });
const done = await page.evaluate(() => window.done);
if (done.error) { console.error(done.error); process.exit(1); }
mkdirSync(join(root, ".out/thumbs"), { recursive: true });
for (const [k, v] of Object.entries(done)) writeFileSync(join(root, `.out/thumbs/${name}${k}.png`), Buffer.from(v.split(",")[1], "base64"));
console.log(name, `${W}x${H}`, samples, "samples", ((Date.now() - t0) / 1000).toFixed(1) + "s"); await browser.close();
