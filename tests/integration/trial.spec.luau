-- Last Ant Standing on the server: who may go in, that only the server's own fight counts, and that it pays once.
local Harness = require("../harness")
local Contender = require("../support/contender")

local function place(w, i)
	local character = w.players[i or 1].Character
	character:PivotTo(character:GetPivot().Rotation + w.mound)
end

local function setup(count)
	local h = Harness.new({ bots = false, seed = 4 })
	h:runScripts("server")
	h:advance(0.1)
	local w = { h = h, players = {}, colonies = {} }
	w.Trial, w.Config = h:shared("Logic/Trial"), h:shared("Config/Trial")
	w.Service = h:serverModule("Services/TrialService")
	w.World = h:serverModule("World")
	w.mound = h:shared("Config/Territories").MOUND.Position
	for i = 1, count or 1 do
		w.players[i] = h:join("P" .. i, 100 + i)
		h:advance(0.5)
		w.colonies[i] = h:serverModule("Services/ColonyService").get(w.players[i])
		w.colonies[i]:set({ "settings", "tutorial" }, 100)
		w.colonies[i]:set({ "queens", "owned", "nettle" }, 1)
		place(w, i)
	end
	return w
end

-- A device that plays honestly: the fight at once, its inputs in batches.
local function device(w, i, skill, seed)
	local ok, run = w.h:request(w.players[i], "TrialStart", "nettle")
	assert(ok, run)
	local d = {
		id = run.id,
		entry = run.entry,
		state = w.Trial.new(run.seed, run.entry),
		log = {},
		marks = {},
		sent = 0,
		begun = w.h.time,
	}
	d.think = Contender.new(w.Trial, w.Config, Contender.skill(skill), seed or 5)
	function d.play(seconds)
		for _ = 1, math.floor(seconds * w.Config.TICKS + 0.5) do
			repeat
				if d.state.phase == "over" then
					return
				end
				local input = d.think(d.state)
				assert(w.Trial.step(d.state, input))
				table.insert(d.log, input)
				table.insert(d.marks, w.Trial.mark(d.state))
			until input < w.Trial.PICK
		end
	end
	function d.bytes(from)
		local last = math.min(#d.log, from + w.Config.BATCH)
		local out = buffer.create(last - from)
		for n = from + 1, last do
			buffer.writeu8(out, n - from - 1, d.log[n])
		end
		return out
	end
	function d.send(mark)
		local sent, answer = w.h:request(
			w.players[i],
			"TrialMoves",
			d.id,
			d.sent,
			d.bytes(d.sent),
			mark or d.marks[math.min(#d.log, d.sent + w.Config.BATCH)] or 0
		)
		if sent then
			d.sent, d.outcome = answer.played, answer.outcome
		end
		return sent, answer
	end
	return d
end

-- Plays to the end. Returns what the server paid.
local function toEnd(w, d, seconds)
	local until_ = w.h.time + (seconds or 900)
	while not d.outcome and w.h.time < until_ do
		w.h:advance(0.5, 0.1)
		d.play(0.5)
		local ok, answer = d.send()
		assert(ok, answer)
		assert(not answer.state, "the two fights differ")
	end
	return d.outcome
end

return {
	["The mound follows the clock, the same on every server"] = function(t)
		local w = setup()
		local C, Clock = w.Config, w.h:shared("Util/Clock")
		for _ = 1, 4 do
			local trial = w.World.root.trial
			local opening, open, changesAt = C.opening(Clock.now())
			t.eq(trial.opening, opening)
			t.eq(trial.open, open)
			t.near(trial.changesAt, changesAt, 0.01)
			t.eq(changesAt % C.PERIOD, if open then C.OPEN else 0)
			w.h:advance(changesAt - Clock.now() + 2, 0.5)
		end
		-- a developer's opening is one of its own
		w.Service.set(true)
		t.eq(w.World.root.trial.open, true)
		t.ok(w.World.root.trial.opening ~= C.opening(Clock.now()))
		w.h:advance(C.OPEN + C.PERIOD, 1)
		t.eq(w.World.root.trial.opening, (C.opening(Clock.now())))
		w.h:assertClean()
	end,

	["Only with a queen one owns"] = function(t)
		local w = setup()
		w.Service.set(true)
		w.colonies[1]:set({ "queens", "owned" }, {})
		local ok, why = w.h:request(w.players[1], "TrialStart", "nettle")
		t.eq(ok, false)
		t.ok(string.find(why, "need a queen", 1, true))
		w.colonies[1]:set({ "queens", "owned" }, { fern = 1 })
		for _, id in { "nettle", "nobody" } do
			w.h:advance(2)
			t.eq((w.h:request(w.players[1], "TrialStart", id)), false)
		end
		w.h:advance(2)
		local fine, run = w.h:request(w.players[1], "TrialStart", "fern")
		t.eq(fine, true)
		t.eq(run.entry.queen, "fern")
		w.h:assertClean()
	end,

	["The army is copied, not taken along"] = function(t)
		local w = setup()
		local h, colony = w.h, w.colonies[1]
		local n = 0
		for id, count in { soldier_den = 2, spitter_perch = 1 } do
			for _ = 1, count do
				n += 1
				colony:set({ "buildings", "9" .. n }, {
					id = id,
					x = 20 + n * 7,
					z = 5,
					rot = 0,
					built = true,
					stored = 0,
					lastTick = 0,
					worker = false,
				})
			end
		end
		h:serverModule("Bus").buildingsChanged:Fire(colony)
		h:advance(90, 0.1)
		w.Service.set(true)
		place(w)
		local soldiers = colony.data.derived.soldiers
		local ok, run = h:request(w.players[1], "TrialStart", "nettle")
		t.ok(ok, run)
		t.eq(#run.entry.ants, math.min(w.Config.army.ants, soldiers))
		local kinds = {}
		for _, ant in run.entry.ants do
			kinds[ant.unit] = true
		end
		t.ok(kinds.soldier and kinds.spitter)
		h:request(w.players[1], "TrialStop", run.id)
		t.eq(colony.data.derived.soldiers, soldiers)
		h:assertClean()
	end,

	["Only from the mound, only when it is open, not during the tutorial"] = function(t)
		local w = setup()
		local p, colony = w.players[1], w.colonies[1]
		w.Service.set(false)
		local ok = w.h:request(p, "TrialStart", "nettle")
		t.eq(ok, false, "closed")
		w.Service.set(true)
		w.h:advance(2)
		colony:set({ "settings", "tutorial" }, 40)
		ok = w.h:request(p, "TrialStart", "nettle")
		t.eq(ok, false, "still learning")
		colony:set({ "settings", "tutorial" }, 100)
		w.h:advance(2)
		p.Character:PivotTo(p.Character:GetPivot() + p.Character:GetPivot().UpVector * 4000)
		ok = w.h:request(p, "TrialStart", "nettle")
		t.eq(ok, false, "far away")
		place(w)
		w.h:advance(2)
		ok = w.h:request(p, "TrialStart", "nettle")
		t.eq(ok, true)
		w.h:assertClean()
	end,

	["A whole run: the avatar waits, the server agrees, and pays once"] = function(t)
		local w = setup()
		w.Service.set(true)
		local p, colony = w.players[1], w.colonies[1]
		local root = p.Character.HumanoidRootPart
		local d = device(w, 1, "good")
		t.eq(root.Anchored, true)
		local before = colony.data.amber
		local outcome = t.ok(toEnd(w, d), "it never ended")
		t.eq(outcome.score, d.state.score)
		t.eq(outcome.wave, d.state.wave)
		t.eq(outcome.amber, w.Config.amber(outcome.wave, d.state.entry.start))
		t.eq(outcome.record, true)
		t.eq(colony.data.amber - before, outcome.amber)
		t.eq(root.Anchored, false)
		t.eq(colony.data.trial.score, outcome.score)
		t.eq(w.World.root.trial.best.score, outcome.score)
		-- asking again changes nothing
		w.h:advance(1)
		local ok, again = d.send()
		t.ok(ok and again.outcome)
		w.h:request(p, "TrialStop", d.id)
		t.eq(colony.data.amber - before, outcome.amber)
		w.h:assertClean()
	end,

	["One run for each opening, used up by the first wave, and a day has a most"] = function(t)
		local w = setup()
		w.Service.set(true)
		local p, colony = w.players[1], w.colonies[1]
		local function quick(wave)
			w.h:advance(2)
			local ok, run = w.h:request(p, "TrialStart", "nettle")
			t.ok(ok, run)
			local s = w.Service.peek(colony)
			s.wave, s.tick, s.kills = wave, 100, 1
			w.h:request(p, "TrialMoves", run.id, 0, buffer.create(1), 0)
			local _, outcome = w.h:request(p, "TrialStop", run.id)
			return outcome
		end
		-- out again before anybody came: nothing is lost
		local ok, run = w.h:request(p, "TrialStart", "nettle")
		t.ok(ok, run)
		w.h:advance(1)
		local _, outcome = w.h:request(p, "TrialStop", run.id)
		t.eq(outcome.unused, true)
		t.eq(outcome.amber, 0)
		t.eq(colony.data.trial.opening, 0)
		t.eq(quick(8).amber, 24)
		t.eq(colony.data.trial.lastWave, 8)
		w.h:advance(2)
		ok = w.h:request(p, "TrialStart", "nettle")
		t.eq(ok, false, "a second run")
		-- nor after coming back
		w.h:leave(p)
		w.h:advance(5)
		p = w.h:join("P1", 101)
		w.players[1] = p
		w.h:advance(1)
		colony = w.h:serverModule("Services/ColonyService").get(p)
		place(w)
		w.h:advance(1)
		ok = w.h:request(p, "TrialStart", "nettle")
		t.eq(ok, false, "a second run after rejoining")
		w.Service.set(true)
		t.eq(quick(4).amber, 10)
		w.h:advance(2)
		w.Service.set(true)
		t.eq(quick(50).amber, 100)
		w.h:advance(2)
		w.Service.set(true)
		local full = quick(50)
		t.eq(full.amber, w.Config.PER_DAY - 134)
		t.eq(full.full, true)
		t.eq(colony.data.trial.today, w.Config.PER_DAY)
		w.h:assertClean()
	end,

	["Nobody plays faster than the clock"] = function(t)
		local w = setup()
		w.Service.set(true)
		local d = device(w, 1, "good")
		d.play(4)
		local ok, answer = d.send()
		t.ok(ok)
		t.ok(answer.played <= w.Config.AHEAD + 5, "four seconds were played at once")
		-- the rest counts once its time has come
		w.h:advance(4)
		_, answer = d.send()
		t.eq(answer.played, #d.log)
		t.eq(answer.state, nil)
		-- standing still does not save up time without end
		w.h:advance(15)
		t.eq(w.Service.peek(w.colonies[1]).tick, d.state.tick)
		local most = 0
		for _ = 1, 8 do
			d.play(3.9)
			_, answer = d.send()
			t.eq(answer.state, nil)
			most = answer.played
		end
		t.ok(most > 300 and most <= 120 + w.Config.BACKLOG + 40, `{most} ticks after 19 seconds`)
		w.h:assertClean()
	end,

	["Nonsense does not help"] = function(t)
		local w = setup(2)
		w.Service.set(true)
		local p = w.players[1]
		local d = device(w, 1, "average")
		w.h:advance(2)
		d.play(1.5)
		d.send()
		local at = d.sent
		local function raw(from, ...)
			local bytes = buffer.create(select("#", ...))
			for i = 1, select("#", ...) do
				buffer.writeu8(bytes, i - 1, (select(i, ...)))
			end
			w.h:advance(0.5)
			return w.h:request(p, "TrialMoves", d.id, from, bytes, 0)
		end
		for _, bytes in { { 241 }, { 243 }, { 64 + 33 }, { 63 }, { 128 + 50 }, { 255 }, { 240 } } do -- cards nobody offered, directions there are not
			local ok, answer = raw(at, table.unpack(bytes))
			t.ok(ok and answer.state, "the server's fight is the answer")
			t.eq(answer.played, at)
		end
		local ok, answer = raw(at + 50, 1, 1)
		t.eq(answer.played, at, "skipped some")
		t.eq(ok, true)
		ok = w.h:request(p, "TrialMoves", d.id, at, buffer.create(5000), 0)
		t.eq(ok, false, "too much at once")
		ok = w.h:request(p, "TrialMoves", d.id, at, "abc", 0)
		t.eq(ok, false, "not a buffer")
		ok = w.h:request(w.players[2], "TrialMoves", d.id, at, buffer.create(1), 0)
		t.eq(ok, false, "somebody else's run")
		-- a device that got it wrong receives the true state and can go on with it
		w.h:advance(1)
		_, answer = d.send(12345)
		t.ok(answer.state)
		t.eq(w.Trial.mark(answer.state), w.Trial.mark(d.state))
		w.h:assertClean()
	end,

	["Leaving, falling silent, a reset: paid for what was reached, and the avatar is free"] = function(t)
		local w = setup(3)
		w.Service.set(true)
		local ds = {}
		for i = 1, 3 do
			ds[i] = device(w, i, "good", i)
		end
		for _ = 1, 60 do
			w.h:advance(0.5, 0.1)
			for _, d in ds do
				d.play(0.5)
				d.send()
			end
		end
		local s = w.Service.peek(w.colonies[1])
		local owed = w.Config.amber(s.wave, s.entry.start)
		local before = w.colonies[1].data.amber
		w.h:leave(w.players[1])
		t.eq(w.colonies[1].data.amber - before, owed)
		w.h:advance(5)
		-- a reset
		local body = w.players[2].Character
		body.Humanoid:TakeDamage(1000)
		t.eq(w.Service.peek(w.colonies[2]), nil)
		t.ok(w.colonies[2].data.trial.score > 0)
		w.h:advance(1)
		local _, answer = ds[2].send()
		t.ok(answer.outcome, "told at the next message")
		-- silence
		w.h:advance(w.Config.SILENCE + 3)
		t.eq(w.Service.peek(w.colonies[3]), nil)
		t.eq(w.players[3].Character.HumanoidRootPart.Anchored, false)
		t.ok(w.colonies[3].data.trial.score > 0)
		w.h:assertClean()
	end,

	["A run goes on when the mound closes, and counts for the opening it began in"] = function(t)
		local w = setup()
		w.Service.set(true)
		local d = device(w, 1, "beginner")
		w.h:advance(1)
		w.Service.set(false)
		local outcome = t.ok(toEnd(w, d))
		t.ok(outcome.amber > 0)
		w.h:advance(1)
		t.eq((w.h:request(w.players[1], "TrialStart", "nettle")), false)
		w.h:assertClean()
	end,

	["Six at once, late in the fight, cost the server little"] = function(t)
		local w = setup(6)
		w.Service.set(true)
		local Units = w.h:serverModule("Services/UnitService")
		Units.squads = function()
			return {
				{ unit = "soldier", count = 20, hp = 1e6, damage = 1 },
				{ unit = "spitter", count = 9, hp = 1e6, damage = 1 },
			}
		end
		local ds = {}
		for i = 1, 6 do
			ds[i] = device(w, i, "stands still", i)
			local s = w.Service.peek(w.colonies[i])
			for _, state in { s, ds[i].state } do -- wave 20, and nobody dies of it
				state.wave = 20
				state.hero.hp, state.hero.most = 1e9, 1e9
				for n = 1, 55 do
					table.insert(state.foes, {
						id = 1000 + n,
						kind = if n % 5 == 0 then "brute" elseif n % 7 == 0 then "spitter" else "nipper",
						x = n % 8 * 10 - 35,
						z = n // 8 * 10 - 35,
						fx = 0,
						fz = 1,
						hp = 1e6,
						mood = "walk",
						left = 0,
						move = "",
						hit = false,
						moonAt = 0,
						prey = 0,
						dazed = 0,
						sx = 0,
						sz = 0,
					})
				end
			end
		end
		local spent, ticks = 0, 0
		for _ = 1, 10 do
			w.h:advance(0.5, 0.1)
			for i, d in ds do
				d.play(0.5)
				local bytes, mark = d.bytes(d.sent), w.Trial.mark(d.state)
				local from = os.clock()
				local ok, answer = w.h:request(w.players[i], "TrialMoves", d.id, d.sent, bytes, mark)
				spent += os.clock() - from
				t.ok(ok and not answer.state, "they differ")
				ticks += answer.played - d.sent
				d.sent = answer.played
			end
		end
		t.ok(ticks >= 6 * 140, "played")
		-- without native code and on a shared machine; 0.05 s of work for each second would be five per cent
		t.ok(spent / 5 < 0.12, `{math.round(spent / 5 * 1000)} ms of work a second`)
		w.h:assertClean()
	end,

	["Old saves get the new field"] = function(t)
		local w = setup()
		local Template = w.h:serverModule("Data/Template")
		local old = Template.new(1000)
		old.trial = nil
		t.eq(Template.upgrade(old, 2000).trial.score, 0)
	end,
}
