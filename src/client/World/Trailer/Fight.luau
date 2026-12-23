--!strict
-- A stretch of "Last Ant Standing" for the film: the game's own fight (Logic/Trial) and its own picture of it (Trial/View),
-- steered by a script instead of a player. The same every time, and the server knows nothing about it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent.Parent
local Config = require(Shared.Config.Trial)
local Palette = require(Shared.Config.Palette)
local Units = require(Shared.Config.Units)
local Logic = require(Shared.Logic.Trial)
local Trove = require(Shared.Util.Trove)
local State = require(Client.State)
local Screen = require(Client.Trial.Screen)
local View = require(Client.Trial.View)

local TICKS = Config.TICKS
local SEED = 11
local WAVE = 15 -- every fifth one brings a Matriarch
local BEFORE = 5.5 -- seconds of the wave that are over when the take starts
local WARM = 40 -- ticks before that in which everybody already climbs out of the ground in the picture
local CAST, DASH = 0.55, 1.75 -- seconds into the take
local ROUND = 9 -- studs from the middle at which she circles
local STRENGTH = 26000
local NEAR = 13 -- studs towards the camera

local function nothing() end

local Fight = {}

function Fight.start(trove: Trove.Trove, queen: string, army: { [string]: number }): (number) -> ()
	local squads: { Logic.Squad } = {}
	for unit, count in army do
		local def = Units.byId[unit]
		table.insert(squads, { unit = unit, count = count, hp = def.hp, damage = def.damage })
	end
	local entry = Logic.entry(queen, STRENGTH, squads)
	entry.start = WAVE
	local s = Logic.new(SEED, entry)
	s.hero.x = ROUND
	local view = View.new(Palette.colony[State.me.identity.color] or Palette.colony[1], entry)
	trove:add(view.destroy)
	local screen = Screen.new({
		dash = nothing,
		cast = nothing,
		pause = nothing,
		resume = nothing,
		leave = nothing,
		choose = nothing,
	}, Config.abilities[queen])
	trove:add(screen.destroy)

	local function steer(): (number, number)
		local hero = s.hero
		local out = math.max(0.01, math.sqrt(hero.x * hero.x + hero.z * hero.z))
		local x, z = hero.x / out, hero.z / out
		local pull = (ROUND - out) / 6
		return -z + x * pull, x + z * pull
	end
	local function tick(dash: boolean, cast: boolean)
		local x, z = steer()
		view.keep(s)
		Logic.step(s, Logic.input(x, z, dash, cast), view.listen)
		s.hero.hp = math.max(s.hero.hp, s.hero.most * 0.62) -- nobody falls in the middle of the film
		for _, ant in s.ants do
			ant.hp = math.max(ant.hp, ant.most * 0.6)
		end
	end
	local before = BEFORE * TICKS
	for i = 1, before do
		tick(false, false)
		for n = #s.foes, 1, -1 do -- nobody between the camera and her
			local foe = s.foes[n]
			if foe.z > NEAR and foe.kind ~= "matriarch" then
				table.remove(s.foes, n)
			end
		end
		if i > before - WARM then
			view.draw(s, 1, 1 / TICKS)
		end
	end
	s.hero.castAt, s.hero.dashAt = s.tick, s.tick

	local last, ahead = 0, 0
	local casts, dashes = false, false
	return function(t: number)
		local dt = t - last
		last = t
		ahead += dt * TICKS
		while ahead >= 1 do
			ahead -= 1
			local cast = not casts and t >= CAST
			local dash = not dashes and t >= DASH
			casts, dashes = casts or cast, dashes or dash
			tick(dash, cast)
		end
		view.draw(s, ahead, dt)
		screen.update(s)
	end
end

return Fight
