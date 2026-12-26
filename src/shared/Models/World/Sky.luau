--!strict
-- Light and air for each `sky` key in Config/Events, plus the everyday sunny look. AmbientController blends between them.
local rgb = Color3.fromRGB

export type Particles =
	"seeds"
	| "rain"
	| "petals"
	| "dust"
	| "embers"
	| "storm"
	| "pollen"
	| "fireflies"
	| "clods"
	| "luck"
	| "sugar"
	| "amber"
export type Sky = {
	clock: number, -- ClockTime
	brightness: number,
	ambient: Color3,
	outdoor: Color3,
	density: number, -- Atmosphere
	haze: number,
	glare: number,
	air: Color3,
	decay: Color3,
	tint: Color3, -- ColorCorrection
	saturation: number,
	contrast: number,
	cloud: Color3,
	particles: Particles,
	lightning: boolean?,
	night: string?, -- the preset it has after dark; without one it is the night's light with these particles
}

local function sky(changes: { [string]: any }): Sky
	local base: any = {
		clock = 13.6,
		brightness = 2.6,
		ambient = rgb(118, 116, 126),
		outdoor = rgb(158, 160, 168),
		density = 0.24,
		haze = 1,
		glare = 0.1,
		air = rgb(206, 226, 240),
		decay = rgb(150, 186, 214),
		tint = rgb(255, 252, 244),
		saturation = 0.12,
		contrast = 0.05,
		cloud = rgb(240, 247, 252),
		particles = "seeds",
	}
	for key, value in changes do
		base[key] = value
	end
	return base
end

return {
	sunny = sky({}),
	rain = sky({
		clock = 10.5,
		brightness = 1.5,
		ambient = rgb(112, 120, 138),
		outdoor = rgb(136, 148, 168),
		density = 0.36,
		haze = 2.2,
		glare = 0,
		air = rgb(168, 186, 204),
		decay = rgb(116, 138, 162),
		tint = rgb(236, 244, 255),
		saturation = 0.02,
		cloud = rgb(158, 172, 190),
		particles = "rain",
	}),
	bloom = sky({
		clock = 9.2,
		brightness = 2.8,
		air = rgb(255, 222, 232),
		decay = rgb(236, 170, 196),
		tint = rgb(255, 244, 248),
		saturation = 0.26,
		cloud = rgb(255, 226, 236),
		particles = "petals",
	}),
	drought = sky({
		clock = 14.6,
		brightness = 3.1,
		ambient = rgb(140, 118, 96),
		outdoor = rgb(182, 160, 130),
		density = 0.32,
		haze = 2.4,
		glare = 0.4,
		air = rgb(250, 220, 168),
		decay = rgb(232, 176, 110),
		tint = rgb(255, 236, 204),
		saturation = -0.06,
		contrast = 0.08,
		cloud = rgb(255, 238, 208),
		particles = "dust",
	}),
	dusk = sky({
		clock = 17.6,
		brightness = 2.2,
		ambient = rgb(120, 92, 112),
		outdoor = rgb(160, 118, 122),
		density = 0.34,
		haze = 2,
		glare = 0.5,
		air = rgb(250, 164, 116),
		decay = rgb(156, 88, 122),
		tint = rgb(255, 226, 210),
		cloud = rgb(250, 156, 130),
		particles = "embers",
	}),
	storm = sky({
		clock = 8,
		brightness = 1.1,
		ambient = rgb(100, 106, 126),
		outdoor = rgb(118, 126, 150),
		density = 0.4,
		haze = 2.6,
		glare = 0,
		air = rgb(130, 142, 166),
		decay = rgb(84, 92, 122),
		tint = rgb(226, 234, 255),
		saturation = -0.06,
		contrast = 0.12,
		cloud = rgb(104, 114, 138),
		particles = "storm",
		lightning = true,
	}),
	-- The good times: bright, each in the colour of what it gives.
	digging = sky({
		clock = 15.2,
		brightness = 2.8,
		outdoor = rgb(172, 156, 138),
		haze = 1.5,
		air = rgb(240, 216, 182),
		decay = rgb(196, 150, 104),
		tint = rgb(255, 244, 226),
		cloud = rgb(252, 238, 216),
		particles = "clods",
	}),
	lucky = sky({
		clock = 12.4,
		brightness = 2.8,
		outdoor = rgb(154, 176, 158),
		air = rgb(204, 244, 206),
		decay = rgb(128, 206, 150),
		tint = rgb(244, 255, 240),
		saturation = 0.24,
		cloud = rgb(232, 255, 228),
		particles = "luck",
	}),
	helpers = sky({
		clock = 8.6,
		brightness = 2.9,
		outdoor = rgb(176, 164, 150),
		glare = 0.3,
		air = rgb(255, 232, 190),
		decay = rgb(250, 190, 130),
		tint = rgb(255, 248, 232),
		saturation = 0.2,
		cloud = rgb(255, 240, 214),
		particles = "seeds",
	}),
	sugar = sky({
		clock = 11.4,
		brightness = 2.9,
		air = rgb(244, 226, 255),
		decay = rgb(206, 178, 240),
		tint = rgb(253, 246, 255),
		saturation = 0.18,
		cloud = rgb(255, 240, 255),
		particles = "sugar",
	}),
	amber = sky({
		-- The world inside a drop of amber: the haze covers the whole sky, and the thick air swallows what is far away.
		-- The ground is kept darker than on other days, so the pale, glowing tokens stand out.
		clock = 17.2,
		brightness = 2,
		ambient = rgb(140, 88, 38),
		outdoor = rgb(184, 118, 48),
		density = 0.52,
		haze = 8,
		glare = 0.6,
		air = rgb(255, 156, 36),
		decay = rgb(214, 92, 8),
		tint = rgb(255, 214, 140),
		saturation = 0.2,
		contrast = 0.1,
		cloud = rgb(255, 170, 62),
		particles = "amber",
		night = "amberNight",
	}),
	amberNight = sky({
		clock = 17.9, -- the sun still touches the edge: under the moon the air would turn grey
		brightness = 1.7,
		ambient = rgb(128, 76, 36),
		outdoor = rgb(158, 94, 40),
		density = 0.54,
		haze = 8,
		glare = 0.3,
		air = rgb(226, 118, 22),
		decay = rgb(150, 56, 8),
		tint = rgb(255, 206, 134),
		saturation = 0.16,
		contrast = 0.1,
		cloud = rgb(206, 118, 40),
		particles = "amber",
	}),
	-- While the Night Market is open. Dark and blue, but soldiers and buildings still stand out from the grass.
	night = sky({
		clock = 22.4,
		brightness = 2.3, -- phones draw without soft light, so what is bright enough on a computer is black there
		ambient = rgb(122, 130, 176),
		outdoor = rgb(136, 150, 206),
		density = 0.28,
		haze = 1.2,
		glare = 0,
		air = rgb(62, 78, 132),
		decay = rgb(28, 34, 78),
		tint = rgb(214, 224, 255),
		saturation = 0.04,
		contrast = 0.03,
		cloud = rgb(74, 86, 134),
		particles = "fireflies",
	}),
	-- Under the ground, for a game that is played there: no weather, and no more sun than it takes to see shapes.
	burrow = sky({
		clock = 12.4,
		brightness = 1.4,
		ambient = rgb(146, 130, 128),
		outdoor = rgb(146, 130, 128),
		density = 0,
		haze = 0,
		glare = 0,
		tint = rgb(255, 240, 224),
		saturation = 0.12,
		contrast = 0.1,
	}),
	haze = sky({
		clock = 15.6,
		brightness = 2.7,
		ambient = rgb(136, 122, 92),
		outdoor = rgb(180, 164, 118),
		density = 0.38,
		haze = 2.8,
		glare = 0.3,
		air = rgb(250, 226, 142),
		decay = rgb(214, 172, 76),
		tint = rgb(255, 246, 214),
		saturation = 0.1,
		cloud = rgb(255, 238, 186),
		particles = "pollen",
	}),
} :: { [string]: Sky }
