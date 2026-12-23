// Camera, light and colour per shot. The camera looks along +Z, so +X is on the left of the picture.
const BLUE = ["#1f8dff", "#7fd0ff", "#d8f3ff"], INK = "#160d12";
export const shots = {
  start: { set: "start", eye: [0.5, 4.2, -17], look: [-0.3, 2.6, 0], fov: 32, span: 26, sun: [.6, 1.1, -.8], sky: ["#5fb0ea", "#a9dbf5", "#e4f4fb"], sat: 1.05,
    outline: { hero: [.05, INK] }, rim: { "*": ["#ffffff", .5] }, cut: ["hero"], fog: ["#cfeefa", 40, 260] },
  empire: { set: "empire", eye: [8, 15, -96], look: [16, 26, 0], fov: 38, span: 70, sun: [.7, 1.0, -.75], sky: ["#0f7dff", "#59c0ff", "#fff0b8"], sat: 1.25, exposure: 1.06,
    outline: { hero: [.12, INK], army: [.07, INK], royal: [.12, "#5a2c06"] }, rim: { "*": ["#ffe39a", 1.1] }, cut: ["hero", "royal", "army"], fog: ["#cfeefa", 110, 520], cloud: [1.05, 1.03, 1] },
  boss: { set: "boss", eye: [4, 5.2, -46], look: [2, 15, 0], fov: 46, span: 75, sun: [.75, .75, -.8], sunColor: "#ffd9a0", sky: ["#3a1470", "#c4387a", "#ffb03a"], fill: "#c79aff", sat: 1.22, exposure: 1.1,
    outline: { hero: [.07, INK], army: [.06, INK], boss: [.14, INK] }, rim: { boss: ["#ff7a2a", 3.2], "*": ["#ffb45a", 1.4] }, cut: ["hero", "boss", "army"], fog: ["#ff9a50", 90, 520], fillPower: 2.2 },
  picnic: { set: "picnic", eye: [-24, 32, -88], look: [62, 20, 24], fov: 39, span: 130, sun: [.3, 1.1, -.7], sky: BLUE, sat: 1.2,
    outline: { army: [.09, INK], flag: [.25, INK], hero: [.18, INK] }, rim: { "*": ["#ffffff", .5] }, cut: ["flag", "hero", "army", "back"], fog: ["#cfeefa", 160, 700] },
  cookie: { set: "cookie", eye: [2.5, 2.0, -31], look: [-5.5, 11.6, 0], fov: 46, span: 45, sun: [.55, .9, -.9], sky: BLUE, sat: 1.2, exposure: 1.05,
    outline: { hero: [.07, INK], cookie: [.14, "#4a1f0a"], fans: [.05, INK] }, rim: { cookie: ["#fff0b0", 1.8], "*": ["#ffffff", .8] }, cut: ["hero", "cookie", "fans"], fog: ["#cfeefa", 70, 420] },
  iconjoy: { set: "iconjoy", eye: [.7, 2.2, -7.4], look: [0, 1.6, -1], fov: 27, span: 8, sun: [.6, 1.0, -.9], sky: BLUE, outline: { hero: [.05, INK] }, rim: { "*": ["#ffffff", 1.3] }, cut: ["hero"], size: [1024, 1024] },
  iconrage: { set: "iconrage", eye: [-.5, 1.3, -7.2], look: [0, 1.6, -1], fov: 30, span: 8, sun: [-.6, 1.0, -.9], sky: ["#7a1000", "#ff7a1a", "#ffd23a"], outline: { hero: [.05, INK] }, rim: { "*": ["#ffd070", 2] }, cut: ["hero"], size: [1024, 1024] },
};
