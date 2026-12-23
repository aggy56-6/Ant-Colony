--!strict
-- A dig site: fresh soil thrown up around the footprint and a frame of lashed twigs. Built at the origin like any model.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kit = require(ReplicatedStorage.Shared.Models.Kit)
local Layers = require(ReplicatedStorage.Shared.Models.World.Layers)

local EARTH = { color = Kit.rgb(116, 78, 50), material = Enum.Material.Ground, shadow = false }
local FRESH = { color = Kit.rgb(168, 118, 76), material = Enum.Material.Ground, shadow = false }
local TWIG = { color = Kit.rgb(134, 92, 58), material = Enum.Material.Wood }
local TWINE = { color = Kit.rgb(232, 214, 160), shadow = false }

return function(w: number, d: number, height: number): Model
	local m = Kit.model("Scaffold")
	local V = Vector3.new
	local x, z = w / 2 - 0.7, d / 2 - 0.7
	Kit.block(m, CFrame.new(), V(w - 1, 2 * (Layers.LAND + Layers.STEP), d - 1), EARTH)
	for side = -1, 1, 2 do
		Kit.egg(m, CFrame.new(0, 0.2, side * (d / 2 - 0.9)), V(w * 0.96, 2, 1.8), FRESH)
		Kit.egg(m, CFrame.new(side * (w / 2 - 0.9), 0.2, 0), V(1.8, 1.7, d * 0.96), FRESH)
	end
	local top = math.clamp(height * 0.85, 5, 26)
	local corners = { V(-x, 0, -z), V(x, 0, -z), V(x, 0, z), V(-x, 0, z) }
	for i, a in corners do
		local b = corners[i % 4 + 1]
		local lean = V(-math.sign(a.X) * 0.35, 0, -math.sign(a.Z) * 0.35)
		Kit.limb(m, a, a + lean + V(0, top + 0.6 + i * 0.35, 0), 0.55, TWIG)
		for _, level in { 0.48, 0.92 } do
			local y = V(0, top * level + (i % 2) * 0.3, 0)
			local over = (b - a).Unit * 0.48
			Kit.limb(m, a + lean * level + y - over, b + lean * level + y + over, 0.4, TWIG)
		end
		Kit.ball(m, CFrame.new(a + lean * 0.92 + V(0, top * 0.92, 0)), 0.95, TWINE)
	end
	Kit.limb(m, corners[1] + V(0, 0.4, 0), corners[4] + V(0, top * 0.9, 0), 0.35, TWIG)
	Kit.limb(m, corners[2] + V(0, top * 0.9, 0), corners[3] + V(0, 0.4, 0), 0.35, TWIG)
	return m
end
