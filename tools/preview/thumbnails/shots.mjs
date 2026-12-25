// Camera, light and colour per shot. The camera looks along +Z, so +X is on the left of the picture.
// shift: moves the picture without turning the camera, in frames (0.3 = the middle lands 30 % further left).
const BLUE = ["#1f8dff", "#7fd0ff", "#d8f3ff"], INK = "#160d12";
export const shots = {
  // round 3
  treasure: { set: "treasure", eye: [0, 10, -78], look: [0, 16.5, 0], fov: 34, span: 50, sun: [.6, 1, -.8], sky: ["#2a0f86", "#5a2be0", "#38b6ff"], fill: "#b9a8ff", sat: 1.25, exposure: 1.08,
    outline: { hero: [.12, INK], egg: [.13, "#1c1440"] }, rim: { egg: ["#fff0a0", 1.2], "*": ["#ffd45a", 1.2] }, cut: ["hero", "egg"], fog: ["#4a50e8", 90, 420], lights: [[[-8, 16, -10], "#ffc83a", 260, 60]] },
  chase: { set: "chase", eye: [3, 7, -72], look: [0, 18, 0], fov: 38, span: 60, sun: [.75, .75, -.8], sunColor: "#ffd9a0", sky: ["#3a1470", "#c4387a", "#ffb03a"], fill: "#c79aff", sat: 1.24, exposure: 1.1,
    outline: { hero: [.1, INK], boss: [.16, INK] }, rim: { boss: ["#ff7a2a", 1.5], "*": ["#ffb45a", .9] }, cut: ["hero", "boss"], fog: ["#ff9a50", 90, 520], fillPower: 2.2 },
  steal: { set: "steal", eye: [0, 12, -78], look: [0, 18, 0], fov: 36, span: 60, sun: [.6, 1, -.8], sky: BLUE, sat: 1.24, exposure: 1.05,
    outline: { hero: [.12, INK], army: [.07, INK], prize: [.12, "#3a1c0a"] }, rim: { "*": ["#ffffff", .6] }, cut: ["hero", "army", "prize"], fog: ["#cfeefa", 110, 520] },
  rich: { set: "rich", eye: [0, 15, -70], look: [0, 19, 0], shift: [-.13, 0], fov: 36, span: 45, sun: [.6, 1, -.8], sky: ["#ff8a00", "#ffc21a", "#fff2a0"], sat: 1.25, exposure: 1.06,
    outline: { hero: [.12, INK], hill: [.06, "#7a3a02"] }, rim: { "*": ["#fff0b0", .7] }, cut: ["hero", "hill"], fog: ["#fff0c0", 110, 520] },
  start: { set: "start", eye: [0.5, 4, -24], look: [.6, 4, 0], shift: [.3, 0], fov: 31, span: 26, sun: [.6, 1.1, -.8], sky: ["#5fb0ea", "#a9dbf5", "#e4f4fb"], sat: 1.05,
    outline: { hero: [.05, INK] }, rim: { "*": ["#ffffff", .3] }, cut: ["hero"], fog: ["#cfeefa", 40, 260] },
  empire: { set: "empire", eye: [4, 9, -84], look: [6, 17, 0], shift: [-.14, 0], fov: 35, span: 60, sun: [.7, 1.0, -.75], sky: ["#0f7dff", "#59c0ff", "#fff0b8"], sat: 1.25, exposure: 1.06,
    outline: { hero: [.1, INK], army: [.06, INK], royal: [.1, "#5a2c06"] }, rim: { "*": ["#ffe39a", .7] }, cut: ["hero", "royal", "army", "back"], fog: ["#cfeefa", 110, 520], cloud: [1.05, 1.03, 1] },
  boss: { set: "boss", eye: [4, 4.4, -46], look: [2, 14, 0], fov: 46, span: 75, sun: [.75, .75, -.8], sunColor: "#ffd9a0", sky: ["#3a1470", "#c4387a", "#ffb03a"], fill: "#c79aff", sat: 1.22, exposure: 1.1,
    outline: { hero: [.07, INK], army: [.06, INK], boss: [.14, INK] }, rim: { boss: ["#ff7a2a", 1.6], "*": ["#ffb45a", .9] }, cut: ["hero", "boss", "army"], fog: ["#ff9a50", 90, 520], fillPower: 2.2 },
  versus: { set: "versus", eye: [4, 10, -50], look: [-1, 12.5, 0], fov: 45, span: 70, sun: [.6, 1, -.8], sky: BLUE, sat: 1.22, exposure: 1.05,
    outline: { hero: [.12, INK], army: [.06, INK], flung: [.07, INK] }, rim: { hero: ["#ffd070", 1.4], "*": ["#ffffff", .6] }, cut: ["hero", "army", "flung"], fog: ["#cfeefa", 90, 460] },
  rarity: { set: "rarity", eye: [0, 14, -68], look: [-7, 20, 0], fov: 41, span: 60, sun: [.6, 1, -.8], sky: ["#0d5fe0", "#2fd0c8", "#d8fff0"], sat: 1.22, exposure: 1.05,
    outline: { titan: [.12, INK], cast: [.07, INK], steps: [.08, INK] }, rim: { titan: ["#7affea", 1], "*": ["#ffffff", .5] }, cut: ["titan", "cast", "steps"], fog: ["#cfeefa", 110, 520] },
  iconjoy: { set: "iconjoy", eye: [.3, 2, -8.4], look: [0, 2.45, -1], fov: 30, span: 8, sun: [.6, 1.0, -.9], sky: BLUE, outline: { hero: [.035, INK] }, rim: { "*": ["#ffffff", .7] }, cut: ["hero"], size: [1024, 1024] },
  iconrage: { set: "iconrage", eye: [-.3, 2.6, -10], look: [0, 4.4, -1], fov: 26, span: 9, sun: [.7, .8, -.7], sky: ["#3a1470", "#c4387a", "#ffb03a"], outline: { hero: [.04, INK] }, rim: { "*": ["#ff7a2a", 1.4] }, cut: ["hero"], size: [1024, 1024] },
};
