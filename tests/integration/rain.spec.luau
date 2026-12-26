-- The Amber Rain: what falls and where, who may pick it up, what it pays, and the same seen from a player's device.
local Harness = require("../harness")

local function boot()
	local h = Harness.new()
	h:shared("Config/Game").EVENT_CHANCE = 0
	h:runScripts("server")
	h:advance(0.1)
	return h
end
local function join(h, name, id)
	local p = h:join(name, id)
	h:advance(1)
	local c = h:serverModule("Services/ColonyService").get(p)
	h:request(p, "Ready")
	h:advance(0.1)
	c:set({ "settings", "tutorial" }, 100)
	return p, c
end
-- Every token the server lets fall from now on, by its number, as the packets say.
local function listen(h)
	local Net, Logic, live, bytes = h:shared("Net"), h:shared("Logic/Rain"), {}, { 0 }
	local fire = Net.fire
	Net.fire = function(player, name, drops, ...)
		if name == "Rain" and drops then
			bytes[1] += buffer.len(drops)
			for _, token in Logic.decode(drops) do
				live[token.id] = token
			end
		end
		fire(player, name, drops, ...)
	end
	return live, bytes
end
local function begin(h)
	h:serverModule("Services/EventService").begin("shower")
	return h:serverModule("World").root.event.endsAt - h:shared("Config/Events").byId.shower.duration
end
-- A lying token of this kind, once there is one.
local function lying(h, live, starts, kind)
	local life = h:shared("Config/Rain").kinds[kind].life
	for _ = 1, 400 do
		local time = h.epoch + h.time - starts
		for _, token in live do
			if token.kind == kind and time > token.at and time < token.at + life - 2 then
				return token
			end
		end
		h:advance(0.25)
	end
	error("none of kind " .. kind)
end
local function stand(h, p, token, off)
	local CF = h:env("server").genv.CFrame
	p.Character:PivotTo(CF.new(token.x + (off or 0), 3, token.z))
end

return {
	["packets come out as they went in"] = function(t)
		local Logic, Rain = boot():shared("Logic/Rain"), boot():shared("Config/Rain")
		local list = {}
		for i = 1, 40 do
			list[i] =
				{ id = 500 + i, x = -899.5 + i * 40, z = 899.25 - i * 40, at = i * 3.5, kind = i % 3 + 1 }
		end
		t.eq(Logic.decode(Logic.encode(list)), list)
		t.eq(Logic.decodeIds(Logic.encodeIds({ 1, 65535, 7 })), { 1, 65535, 7 })
		t.eq(Logic.amber(0), 0)
		t.eq(Logic.amber(1), 1, "nobody who took part goes home with nothing")
		t.eq(Logic.amber(1e6), Rain.pay.most)
		-- tokens of a stroller, an ordinary runner, a good one and the very best, as simulated
		for tokens, range in { [170] = { 5, 8 }, [400] = { 10, 15 }, [600] = { 14, 17 }, [1100] = { 23, 23 } } do
			local amber = Logic.amber(tokens)
			t.ok(amber >= range[1] and amber <= range[2], `{tokens} tokens: {amber}`)
		end
		for amber = 2, Rain.pay.most do
			t.eq(Logic.amber(Logic.tokens(amber)), amber)
			t.eq(Logic.amber(Logic.tokens(amber) - 1), amber - 1, "what the counter says")
		end
	end,
	["a tireless player earns much, but only the very best earn the most"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		local Rain, Logic = h:shared("Config/Rain"), h:shared("Logic/Rain")
		local V, CF = h:env("server").genv.Vector3, h:env("server").genv.CFrame
		local World = h:serverModule("World")
		p.Character:PivotTo(CF.new(0, 3, 300))
		local live, bytes = listen(h)
		local starts, before, kinds = begin(h), c.data.amber, { 0, 0, 0 }
		while World.root.event.id do
			local now = h.epoch + h.time - starts
			local at = p.Character:GetPivot().Position
			local best, gap, ids = nil, math.huge, {}
			for id, token in live do
				local way = (V.new(token.x, at.Y, token.z) - at).Magnitude
				if now > token.at + Rain.kinds[token.kind].life then
					live[id] = nil
				elseif now > token.at and way < Rain.touch then
					table.insert(ids, id)
					kinds[token.kind] += 1
					live[id] = nil
				elseif now > token.at and (token.kind == 3 or way < gap) then
					best, gap = token, if token.kind == 3 then 0 else way -- a jackpot first
				end
			end
			if #ids > 0 then
				t.ok(h:request(p, "TakeRain", Logic.encodeIds(ids)))
			end
			if best then
				local way = V.new(best.x, at.Y, best.z) - at
				p.Character:PivotTo(CF.new(at + way.Unit * math.min(way.Magnitude, 24 * 0.25)))
			end
			h:advance(0.25)
		end
		t.ok(kinds[1] > 100 and kinds[2] > 10 and kinds[3] >= 1, table.concat(kinds, " "))
		local won = c.data.amber - before
		t.ok(won >= 18 and won <= Rain.pay.most + Rain.pay.bonus, won)
		t.ok(bytes[1] < 10000, bytes[1])
		t.eq(World.root.rain, nil)
		h:assertClean()
	end,
	["the server checks every pick-up: place, time, once, and nobody in a game"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		local q, other = join(h, "B", 2)
		local Logic, World = h:shared("Logic/Rain"), h:serverModule("World")
		local novice, learning = join(h, "C", 3)
		learning:set({ "settings", "tutorial" }, 20)
		stand(h, p, { x = 0, z = 300 })
		stand(h, q, { x = 10, z = 300 })
		local live = listen(h)
		local function ask(player, ...)
			local ok, total = h:request(player, "TakeRain", Logic.encodeIds({ ... }))
			return if ok then total else nil
		end
		t.eq(ask(p, 1), nil, "it does not rain")
		local starts = begin(h)
		local token = lying(h, live, starts, 1)
		stand(h, p, token, 60)
		t.eq(ask(p, token.id), 0, "too far")
		stand(h, novice, token)
		t.eq(ask(novice, token.id), nil, "first lessons first")
		stand(h, p, token)
		p.Character.HumanoidRootPart.Anchored = true
		t.eq(ask(p, token.id), nil, "held by a game")
		p.Character.HumanoidRootPart.Anchored = false
		t.eq(ask(p, token.id, token.id, 60000), 1, "once, and no made-up ones")
		stand(h, q, token)
		t.eq(ask(q, token.id), 0, "first come, first served")
		for id, one in live do
			if one.at > h.epoch + h.time - starts + 0.6 then
				stand(h, p, one)
				t.eq(ask(p, id), 1, "still in the air")
				break
			end
		end
		-- a jackpot is for everybody who gets there
		local jackpot = lying(h, live, starts, 3)
		stand(h, p, jackpot)
		stand(h, q, jackpot, 5)
		t.eq(ask(p, jackpot.id), 26)
		t.eq(ask(p, jackpot.id), 26)
		t.eq(ask(q, jackpot.id), 25)
		h:advance(1.5)
		t.eq(World.root.rain.total, 51)
		t.eq(World.root.rain.top[1].id, "1")
		t.eq(#World.root.rain.top, 2)
		-- leaving early
		local amber = other.data.amber
		h:leave(q)
		t.eq(other.data.amber, amber + Logic.amber(25))
		amber = c.data.amber
		h:serverModule("Services/EventService").finish()
		h:advance(0.5)
		t.eq(c.data.amber, amber + Logic.amber(26))
		t.eq(h:request(p, "TakeRain", Logic.encodeIds({ 1 })), false)
		h:assertClean()
	end,
	["leaving and coming back in the same rain pays the difference, never twice"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		local Logic, Rain = h:shared("Logic/Rain"), h:shared("Config/Rain")
		stand(h, p, { x = 0, z = 300 })
		local live = listen(h)
		local starts, before = begin(h), c.data.amber
		local jackpot = lying(h, live, starts, 3)
		stand(h, p, jackpot)
		t.ok(h:request(p, "TakeRain", Logic.encodeIds({ jackpot.id })))
		h:leave(p)
		h:advance(2)
		local p2, c2 = join(h, "A", 1)
		t.eq(c2.data.amber, before + Logic.amber(25))
		table.clear(live)
		stand(h, p2, { x = 0, z = 300 })
		jackpot = lying(h, live, starts, 3)
		stand(h, p2, jackpot)
		local _, total = h:request(p2, "TakeRain", Logic.encodeIds({ jackpot.id }))
		t.eq(total, 2 * Rain.kinds[3].worth)
		h:serverModule("Services/EventService").finish()
		h:advance(0.5)
		t.eq(c2.data.amber, before + Logic.amber(total))
		h:assertClean()
	end,
	["on the device: the counter shows, running over tokens takes them, and a card tells the end"] = function(
		t
	)
		local h = boot()
		local p = h:join("A", 1)
		h:advance(0.5)
		h:runScripts("client", p)
		h:advance(1)
		local c = h:serverModule("Services/ColonyService").get(p)
		c:set({ "settings", "tutorial" }, 100)
		stand(h, p, { x = 0, z = 300 })
		local live = listen(h)
		local starts = begin(h)
		h:advance(12, 1 / 20)
		local card = t.ok(p.PlayerGui:FindFirstChild("RainCard"))
		local CF = h:env("server").genv.CFrame
		for _ = 1, 12 do
			local token = lying(h, live, starts, 1)
			live[token.id] = nil
			p.Character:PivotTo(CF.new(token.x, 3, token.z))
			h:advance(0.3, 1 / 20)
		end
		h:advance(1.5, 1 / 20)
		local total = h:serverModule("World").root.rain.total
		t.ok(total >= 10, total)
		t.eq(card:FindFirstChild("Own", true).Text, tostring(total))
		local tells = card:FindFirstChild("Worth", true).Text
		t.ok(tells:find("Amber so far. Next at"), tells)
		-- in a game the counter is out of the way, and nothing is picked up
		local Bridge = h:find("StarterPlayer/StarterPlayerScripts/Client/Bridge", h:env("client", p))
		Bridge.play:Fire(true)
		h:advance(0.5)
		t.eq(card.Enabled, false)
		h:serverModule("Services/EventService").finish()
		h:advance(1)
		t.eq(p.PlayerGui:FindFirstChild("RainCard"), nil)
		t.eq(p.PlayerGui.Overlay:FindFirstChild("Gems", true), nil, "it waits for the end of the game")
		Bridge.play:Fire(false)
		h:advance(4)
		t.eq(
			p.PlayerGui.Overlay:FindFirstChild("Gems", true).Text,
			"+" .. h:shared("Logic/Rain").amber(total)
		)
		h:advance(15)
		t.eq(p.PlayerGui.Overlay:FindFirstChild("Gems", true), nil, "and goes by itself")
		h:assertClean()
	end,
}
