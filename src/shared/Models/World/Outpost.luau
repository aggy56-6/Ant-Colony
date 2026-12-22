--!strict
-- A termite outpost: mud spires thrown up during the invasion event. Drawn by clients while the camp stands.
local Kit = require(script.Parent.Parent.Kit)
local Layout = require(script.Parent.Layout)
local Props = require(script.Parent.Props)
local V, C = Vector3.new, CFrame.new
local rgb = Kit.rgb
local Angles = CFrame.Angles
local M = Enum.Material

return function(radius: number): Model
	local m = Kit.model("Outpost")
	local rng = Kit.random("outpost")
	local mud = rgb(178, 112, 78)
	Props.disc(m, C(), 0.2, radius * 2.1, rgb(138, 92, 70))
	Props.disc(m, C(), 0.3, radius * 1.7, rgb(158, 106, 80))
	for i, spot in { { 0, 1 }, { 46, 0.7 }, { 125, 0.8 }, { 180, 0.6 }, { 240, 0.95 }, { 305, 0.65 } } do
		local base = C(Layout.polar(spot[1], radius + 1)) * Angles(0, i, 0)
		local s = spot[2]
		local h = 30 * s
		Kit.egg(m, base * C(0, h * 0.3, 0), V(13 * s, h, 12 * s), { color = mud, material = M.Ground })
		Kit.egg(
			m,
			base * Angles(0.08, 0, 0.1) * C(0, h * 0.62, 0),
			V(8 * s, h * 0.9, 8 * s),
			{ color = Kit.shade(mud, 0.1), material = M.Ground }
		)
		Kit.egg(
			m,
			base * C(5 * s, h * 0.3, 2),
			V(6 * s, h * 0.66, 6 * s),
			{ color = Kit.shade(mud, -0.1), material = M.Ground }
		)
		Kit.egg(
			m,
			base * C(0, h * 0.34, -5.6 * s),
			V(3, 4, 1.6) * s,
			{ color = rgb(255, 132, 60), material = M.Neon, shadow = false }
		)
	end
	for i = 1, 5 do
		Props.pebble(m, C(Layout.polar(i * 71, radius * 0.8)), rng, rng:NextNumber(2, 4), mud)
	end
	return m
end
