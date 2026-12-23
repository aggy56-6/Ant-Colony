--!strict
-- A termite outpost: mud spires thrown up during the invasion event. Drawn by clients while the camp stands.
local Kit = require(script.Parent.Parent.Kit)
local Layers = require(script.Parent.Layers)
local Layout = require(script.Parent.Layout)
local Props = require(script.Parent.Props)
local V, C = Vector3.new, CFrame.new
local rgb = Kit.rgb
local Angles = CFrame.Angles
local M = Enum.Material
local floor = Layers.floor

return function(radius: number): Model
	local m = Kit.model("Outpost")
	local rng = Kit.random("outpost")
	local mud = rgb(178, 112, 78)
	Props.disc(m, C(), floor(1), radius * 2.1, rgb(138, 92, 70))
	Props.disc(m, C(), floor(2), radius * 1.7, rgb(158, 106, 80))
	for i, spot in { { 0, 1 }, { 46, 0.7 }, { 125, 0.8 }, { 180, 0.6 }, { 240, 0.95 }, { 305, 0.65 } } do
		local base = C(Layout.polar(spot[1], radius + 1)) * Angles(0, i, 0)
		local s = spot[2]
		local h = 30 * s
		for step = 0, 4 do -- storeys of packed mud, each set back and turned a little
			local w = (15 - step * 2.7) * s
			Kit.block(
				m,
				base * C(step % 2 * 0.8 * s, h * (0.12 + step * 0.22), 0) * Angles(0, step * 0.22, 0),
				V(w, h * 0.26, w * 0.86),
				{ color = Kit.shade(mud, step * 0.06 - step % 2 * 0.08), material = M.Ground }
			)
		end
		Kit.block(m, base * C(0, h * 0.13, -6.6 * s), V(3.4, 4.6, 1.2) * s, {
			color = rgb(255, 132, 60),
			material = M.Neon,
			shadow = false,
		})
	end
	for i = 1, 5 do
		Props.pebble(m, C(Layout.polar(i * 71, radius * 0.8)), rng, rng:NextNumber(2, 4), mud)
	end
	return m
end
