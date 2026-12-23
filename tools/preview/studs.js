// Classic Roblox surfaces for the previews: `p.u` = surface of the +X, -X, +Y, -Y, +Z, -Z faces ("s" stud, "i" inlet, "-" smooth).
function studKit(T) {
  const draw = kind => {
    const c = document.createElement("canvas"); c.width = c.height = 128; const g = c.getContext("2d");
    g.fillStyle = "#f4f4f4"; g.fillRect(0, 0, 128, 128); g.strokeStyle = "rgba(0,0,0,.07)"; g.lineWidth = 3; g.strokeRect(0, 0, 128, 128);
    const ring = (dx, dy, r, style) => { g.fillStyle = style; g.beginPath(); g.arc(64 + dx, 64 + dy, r, 0, 7); g.fill(); };
    if (kind === "s") { ring(3, 6, 40, "rgba(0,0,0,.28)"); ring(0, 0, 38, "#d9d9d9"); ring(-1.5, -2, 35, "#fff"); }
    else { ring(0, 0, 38, "#b4b4b4"); ring(2.5, 4, 34, "#d2d2d2"); }
    const t = new T.CanvasTexture(c); t.wrapS = t.wrapT = T.RepeatWrapping; t.anisotropy = 8; return t;
  };
  const maps = { s: draw("s"), i: draw("i") };
  return (p, material) => {
    const geometry = new T.BoxGeometry(1, 1, 1), uv = geometry.attributes.uv, [x, y, z] = p.z;
    const spans = [[z, y], [z, y], [x, z], [x, z], [x, y], [x, y]];
    for (let i = 0; i < 24; i++) uv.setXY(i, uv.getX(i) * spans[i >> 2][0], uv.getY(i) * spans[i >> 2][1]);
    return [geometry, [...p.u].map(k => { if (!maps[k]) return material; const m = material.clone(); m.map = maps[k]; return m; })];
  };
}
