-- Screen metrics: a phone held upright has a layout of its own, everything else keeps its numbers.
local roblox = require("@lune/roblox")
local Harness = require("../harness")
local V2 = roblox.Vector2

local function metrics(width, height, touch)
	local h = Harness.new({ viewport = V2.new(width, height) })
	h:service("UserInputService")._props.TouchEnabled = touch
	h:service("GuiService")._props.TopbarInset = roblox.Rect.new(164, 0, width, 58)
	local View =
		h:find("StarterPlayer/StarterPlayerScripts/Client/UI/View", h:env("client", h:join("Maple", 7)))
	View.update(V2.new(width, height))
	return View
end

-- As they were before phones could be held upright: scale, width, height, bar, compact, touch, windowWidth,
-- windowHeight, windowY, least, windowZoom, jump, jumpSize.
local ORDER = {
	"scale",
	"width",
	"height",
	"bar",
	"compact",
	"touch",
	"windowWidth",
	"windowHeight",
	"windowY",
	"least",
	"windowZoom",
	"jump",
	"jumpSize",
}
local BEFORE = {
	{ 1920, 1080, false, 1.2, 1600, 900, 137, false, 54, 1100, 690, 436, 1, 1, 0, 0 },
	{ 1600, 900, false, 1, 1600, 900, 164, false, 54, 1100, 690, 436, 1, 1, 0, 0 },
	{ 1366, 768, false, 0.85333, 1600.78125, 900, 193, false, 54, 1100, 690, 436, 1, 1, 0, 0 },
	{ 1100, 620, false, 0.6875, 1600, 901.81818, 239, true, 74, 1220, 760, 450.90909, 15, 0.92, 0, 0 },
	{ 960, 540, false, 0.6, 1600, 900, 274, true, 74, 1220, 760, 450, 17, 0.92, 0, 0 },
	{ 640, 360, false, 0.54237, 1180, 663.75, 303, true, 74, 1156, 643.75, 331.875, 17, 1.01775, 0, 0 },
	{ 2560, 1440, false, 1.6, 1600, 900, 103, false, 54, 1100, 690, 436, 1, 1, 0, 0 },
	{ 1024, 768, true, 0.64, 1600, 1200, 257, true, 74, 1220, 760, 600, 16, 0.92, 338, 120 },
	{ 768, 1024, true, 0.6, 1280, 1706.66667, 274, true, 74, 1220, 760, 853.33333, 19, 0.8, 360, 120 },
	{ 1024, 1366, true, 0.64, 1600, 2134.375, 257, true, 74, 1220, 760, 1067.1875, 18, 0.8, 338, 120 },
	{ 844, 390, true, 0.6, 1406.66667, 650, 274, true, 74, 1220, 630, 325, 17, 0.92, 160, 70 },
	{ 812, 375, true, 0.6, 1353.33333, 625, 274, true, 74, 1220, 605, 312.5, 17, 0.92, 160, 70 },
	{
		667,
		375,
		true,
		0.56525,
		1180,
		663.41829,
		291,
		true,
		74,
		1156,
		643.41829,
		331.70915,
		17,
		0.97655,
		170,
		70,
	},
	{
		568,
		320,
		true,
		0.48136,
		1180,
		664.78873,
		341,
		true,
		74,
		1156,
		644.78873,
		332.39437,
		17,
		1.14676,
		200,
		70,
	},
	{ 800, 360, true, 0.6, 1333.33333, 600, 274, true, 74, 1220, 580, 300, 17, 0.92, 160, 70 },
	{ 600, 620, false, 0.50847, 1180, 1219.33333, 323, true, 74, 1156, 760, 609.66667, 23, 0.8, 0, 0 },
}

return {
	["a phone held upright is 640 wide, windows fill it, and a thumb hits what is there"] = function(t)
		for _, size in { { 360, 800 }, { 375, 667 }, { 390, 844 }, { 430, 932 }, { 320, 568 } } do
			for _, touch in { true, false } do
				local View = metrics(size[1], size[2], touch)
				local what = `{size[1]}x{size[2]}`
				t.ok(View.upright and View.compact, what)
				t.near(View.width, 640, 0.01, what)
				t.near(View.scale, size[1] / 640, 0.001, what)
				t.near(View.windowWidth, View.width, 0.01, what)
				t.near(View.windowHeight, View.height, 0.01, what)
				t.ok(View.touch * View.scale * View.windowZoom >= 44, `{what}: {View.touch}`)
				t.ok(View.least * View.scale * View.windowZoom >= 9, `{what}: {View.least}`)
				t.near(View.top * View.scale, 58, 0.01, what)
				t.near(View.bar * View.scale, 164, 1, what)
				t.near(View.jump * View.scale, if touch then 96 else 0, 1, what)
			end
		end
	end,
	["turning the phone asks for a new layout"] = function(t)
		local View = metrics(812, 375, true)
		t.eq(View.upright, false)
		t.eq(View.update(V2.new(812, 375)), false)
		t.eq(View.update(V2.new(375, 812)), true)
		t.eq(View.upright, true)
		t.eq(View.update(V2.new(375, 812)), false)
		t.eq(View.update(V2.new(812, 375)), true)
		t.eq(View.upright, false)
	end,
	["every other screen keeps the numbers it had"] = function(t)
		for _, row in BEFORE do
			local View = metrics(row[1], row[2], row[3])
			local what = `{row[1]}x{row[2]}`
			t.eq(View.upright, false, what)
			for i, name in ORDER do
				local was, now = row[i + 3], View[name]
				if type(was) == "number" then
					t.near(now, was, 0.001, `{what}: {name}`)
				else
					t.eq(now, was, `{what}: {name}`)
				end
			end
		end
	end,
}
