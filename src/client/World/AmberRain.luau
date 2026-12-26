--!strict
-- The Amber Rain as a player sees it: coins and gems coming down, a beam where a big one will land, running over them.
-- What falls and what counts is the server's (RainService); here a token is shown as taken at once, and the counter
-- follows the server's number. Parts are made once and used again.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Events = require(Shared.Config.Events)
local Rain = require(Shared.Config.Rain)
local Logic = require(Shared.Logic.Rain)
local Kit = require(Shared.Models.Kit)
local Net = require(Shared.Net)
local Clock = require(Shared.Util.Clock)
local Bridge = require(Client.Bridge)
local Calm = require(Client.Calm)
local State = require(Client.State)
local Movers = require(Client.Effects.Movers)
local Particles = require(Client.Effects.Particles)
local Motion = require(Client.UI.Motion)
local RainCard = require(Client.UI.RainCard)
local Theme = require(Client.UI.Theme)
local Ui = require(Client.UI.Ui)
local AmberDrop = require(script.Parent.AmberDrop)
local Sight = require(script.Parent.Sight)

local EVENT = "shower"
local JACKPOT = 3
local DROP = 0.9 -- seconds a token can be seen falling
local HIGH = 80 -- studs it comes down from
local POOL = { 120, 24, 6 } -- of each kind in view at once, nearest first; the first two are halved in low detail
local SEEN = 190 -- studs
local HEAR = 70
local SORT = 0.25 -- seconds between two looks at which tokens are near
local SEND = 0.12 -- seconds pick-ups are collected before they are sent
local COMBO = 1.6 -- seconds without a token end it
local BLINK = 3 -- seconds before one fades
local HOME = 0.13 -- seconds it takes to fly to the player
local FLAT = Vector3.new(1, 0, 1)
local PARK = CFrame.new(0, -500, 0)
local HONEY, GOLD = Kit.rgb(255, 166, 38), Kit.rgb(255, 216, 84)
-- Everything around is amber while it rains, so tokens and marks stand out by being far lighter, with a dark rim.
local PALE, RIM = Kit.rgb(255, 244, 178), Kit.rgb(92, 36, 8)
local HOVER = { 2.1, 3, 6 }

type Body = { kind: number, parts: { BasePart }, offsets: { CFrame }, shown: boolean, mark: Mark? }
type Mark = { beam: BasePart, disc: BasePart, gui: BillboardGui, text: TextLabel }
type Token = Logic.Token & { ground: Vector3, body: Body?, landed: boolean, announced: boolean, gap: number }

local AmberRain = {}
local folder: Folder
local live: { [number]: Token } = {}
local free: { { Body } } = { {}, {}, {} }
local made = { 0, 0, 0 }
local flying: { { body: Body, from: Vector3, since: number } } = {}
local mine: { number } = {}
local sending, sentAt, sorted = 0, 0, 0
local starts: number? = nil
local waveShown = 0
local own, combo, lastCatch = 0, 0, 0
local lowDetail = false
local spinning = true

---------------------------------------------------------------- pictures

local function shape(kind: number): Model
	if kind == JACKPOT then
		return AmberDrop.gem(10)
	end
	-- a coin on edge, facing Z: small ones plain, big ones twice as wide with a gold rim and an amber heart
	local m = Kit.model("Token")
	local wide = if kind == 1 then 2.7 else 5
	local thick = wide * 0.24
	local edge = CFrame.Angles(math.pi / 2, 0, 0)
	Kit.cylinder(m, edge, thick, wide, { color = RIM, shadow = false })
	if kind == 2 then
		Kit.cylinder(m, edge, thick * 1.06, wide * 0.9, { color = GOLD, shadow = false })
	end
	Kit.cylinder(m, edge, thick * 1.12, wide * 0.72, {
		color = PALE,
		material = Enum.Material.Neon,
		shadow = false,
	})
	if kind == 2 then
		Kit.block(
			m,
			CFrame.Angles(0, 0, math.pi / 4),
			Vector3.new(wide * 0.3, wide * 0.3, thick * 1.3),
			{ color = HONEY, material = Enum.Material.Neon, shadow = false }
		)
	end
	return m
end

local function marker(): Mark
	local light = { color = PALE, material = Enum.Material.Neon, shadow = false, transparency = 0.45 }
	local beam = Kit.cylinder(folder, PARK, 150, 3.4, light)
	local disc = Kit.cylinder(folder, PARK, 0.12, 1, light)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Jackpot"
	gui.Adornee = disc
	gui.Size = UDim2.new(0, 190, 0, 60)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 15, 0)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = 400
	gui.ResetOnSpawn = false
	gui.Enabled = false
	local text = Ui.title("", 30, "gold", {
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = gui,
	}, 4)
	gui.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
	return { beam = beam, disc = disc, gui = gui, text = text }
end

local function most(kind: number): number
	return if lowDetail and kind ~= JACKPOT then POOL[kind] // 2 else POOL[kind]
end

local function take(kind: number): Body?
	local body = table.remove(free[kind])
	if body then
		return body
	elseif made[kind] >= most(kind) then
		return nil
	end
	made[kind] += 1
	local model = shape(kind)
	local parts: { BasePart }, offsets: { CFrame } = {}, {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local part = d :: BasePart
			part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
			table.insert(parts, part)
			table.insert(offsets, part.CFrame)
			part.CFrame = PARK
		end
	end
	model.Parent = folder
	return {
		kind = kind,
		parts = parts,
		offsets = offsets,
		shown = false,
		mark = if kind == JACKPOT then marker() else nil,
	}
end

local moved: { BasePart }, frames: { CFrame } = {}, {}
local function move(body: Body, at: CFrame?)
	if not at and not body.shown then
		return
	end
	body.shown = at ~= nil
	for i, part in body.parts do
		table.insert(moved, part)
		table.insert(frames, if at then at * body.offsets[i] else PARK)
	end
end

local function flush()
	if #moved > 0 then
		Workspace:BulkMoveTo(moved :: { any }, frames, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(moved)
		table.clear(frames)
	end
end

local function rest(body: Body)
	move(body, nil)
	local mark = body.mark
	if mark then
		mark.beam.CFrame, mark.disc.CFrame = PARK, PARK
		mark.gui.Enabled = false
	end
	table.insert(free[body.kind], body)
end

-- "+5" over the place, a few of them used in turn.
local floats: { { gui: BillboardGui, anchor: BasePart, text: TextLabel, since: number } } = {}
local nextFloat = 1
local function float(at: Vector3, text: string, color: Color3, big: boolean)
	local f = floats[nextFloat]
	if not f then
		local anchor = Kit.block(folder, PARK, Vector3.one * 0.2, { transparency = 1, shadow = false })
		anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = false, false, false
		local gui = Instance.new("BillboardGui")
		gui.Name = "RainGain"
		gui.Adornee = anchor
		gui.AlwaysOnTop = true
		gui.LightInfluence = 0
		gui.ResetOnSpawn = false
		local label = Ui.fit("", 60, {
			Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = gui,
		}, 3)
		gui.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
		f = { gui = gui, anchor = anchor, text = label, since = 0 }
		floats[nextFloat] = f
	end
	nextFloat = nextFloat % 8 + 1
	f.anchor.Position = at
	f.gui.Size = if big then UDim2.fromScale(9, 4) else UDim2.fromScale(5, 2.2)
	f.gui.Enabled = true
	f.text.Text, f.text.TextColor3 = text, color
	f.since = os.clock()
end

---------------------------------------------------------------- picking up

local function feet(): Vector3?
	local character = (Players.LocalPlayer :: Player).Character
	local root = character and (character:FindFirstChild("HumanoidRootPart") :: any) :: BasePart?
	if not root or root.Anchored or Calm.away or Calm.learning() then
		return nil -- held at the mound by a game, or busy with the first lessons
	end
	return root.Position
end

local function catch(token: Token, now: number)
	live[token.id] = nil
	table.insert(mine, token.id)
	local kind = Rain.kinds[token.kind]
	own += kind.worth
	combo = if now - lastCatch < COMBO then combo + 1 else 1
	lastCatch = now
	RainCard.count(own, combo)
	local top = token.ground + Vector3.new(0, HOVER[token.kind], 0)
	local pitch = 1 + math.min(combo - 1, 20) * 0.035
	if token.kind == JACKPOT then
		Bridge.sound:Fire("jackget")
		Particles.burst("spark", top, GOLD, 50, 2.6)
		Movers.ring(token.ground + Vector3.new(0, 0.4, 0), 22, HONEY, 0.7, 0, 0.3)
		float(top + Vector3.new(0, 3, 0), `JACKPOT +{kind.worth}`, Theme.spark, true)
	else
		Bridge.sound:Fire(if token.kind == 2 then "tokenbig" else "tokenget", pitch)
		Particles.burst(
			"spark",
			top,
			HONEY,
			if token.kind == 2 then 14 else 5,
			if token.kind == 2 then 1.4 else 0.9
		)
		if token.kind == 2 then
			Movers.ring(token.ground + Vector3.new(0, 0.4, 0), 9, HONEY, 0.4, 0, 0.35)
		end
		float(
			top + Vector3.new(0, 1.5, 0),
			`+{kind.worth}`,
			if token.kind == 2 then Theme.spark else Theme.white,
			token.kind == 2
		)
	end
	local body = token.body
	if body then
		token.body = nil
		if body.mark then
			rest(body)
		else
			table.insert(flying, { body = body, from = top, since = now })
		end
	end
end

local function send(now: number)
	if #mine == 0 or now - sentAt < SEND then
		return
	end
	sentAt = now
	local ids = {}
	for _ = 1, math.min(#mine, 32) do
		table.insert(ids, table.remove(mine, 1) :: number)
	end
	local run = starts
	sending += 1
	task.spawn(function()
		local ok, total = Net.request("TakeRain", Logic.encodeIds(ids))
		sending -= 1
		if ok and starts == run and sending == 0 and #mine == 0 and type(total) == "number" then
			own = total -- what somebody else had first doesn't count
			RainCard.count(own, combo)
		end
	end)
end

---------------------------------------------------------------- every frame

local function drop(token: Token)
	live[token.id] = nil
	if token.body then
		rest(token.body)
		token.body = nil
	end
end

local function clear()
	for _, token in table.clone(live) do
		drop(token)
	end
	for _, f in flying do
		rest(f.body)
	end
	table.clear(flying)
	table.clear(mine)
end

-- Gives the pictures to the tokens nearest to the camera.
local near: { Token } = {}
local function sort(eye: Vector3, time: number)
	table.clear(near)
	for _, token in live do
		local kind = Rain.kinds[token.kind]
		if time > token.at + kind.life then
			drop(token)
		else
			token.gap = ((token.ground - eye) * FLAT).Magnitude
			local soon = time > token.at - (if token.kind == JACKPOT then kind.warn else DROP) - SORT
			local seen = token.gap < SEEN or token.kind == JACKPOT
			if soon and seen then
				table.insert(near, token)
			elseif token.body and not seen then
				rest(token.body)
				token.body = nil
			end
		end
	end
	table.sort(near, function(a, b)
		return a.gap < b.gap
	end)
	local rank = { 0, 0, 0 }
	for _, token in near do
		rank[token.kind] += 1
		if token.body and rank[token.kind] > most(token.kind) then
			rest(token.body)
			token.body = nil
		end
	end
	for _, token in near do
		rank[token.kind] = 0
	end
	for _, token in near do
		rank[token.kind] += 1
		if not token.body and rank[token.kind] <= most(token.kind) then
			token.body = take(token.kind)
		end
	end
end

local function jackpot(token: Token, mark: Mark, time: number)
	local left = token.at - time
	local still = Motion.still()
	local wide = if left > 0 then 8 + 18 * left / Rain.kinds[JACKPOT].warn else 13
	mark.disc.Size = Vector3.new(0.12, wide, wide)
	local up = CFrame.Angles(0, 0, math.pi / 2)
	mark.disc.CFrame = CFrame.new(token.ground + Vector3.new(0, 0.35, 0)) * up
	mark.beam.CFrame = CFrame.new(token.ground + Vector3.new(0, 75, 0)) * up
	local see = if still or left <= 0 then 0.5 else 0.45 + 0.3 * math.sin(time * 14)
	mark.beam.Transparency, mark.disc.Transparency = see, see
	mark.gui.Enabled = true
	local text = if left > 0
		then `JACKPOT in {math.ceil(left)}`
		else `+{Rain.kinds[JACKPOT].worth} for everyone!`
	if mark.text.Text ~= text then
		mark.text.Text = text
	end
	if not token.announced then
		token.announced = true
		if token.gap < SEEN then
			Bridge.sound:Fire("jackfall")
		end
	end
end

local function step()
	local begun = starts
	if not begun then
		return
	end
	local time, now = Clock.now() - begun, os.clock()
	local wave, index = Logic.wave(time)
	if wave and index ~= waveShown then
		waveShown = index
		if wave.name and not Calm.learning() then
			RainCard.shout(wave.name)
			if index == #Rain.waves - 1 and not Calm.away then
				Bridge.sound:Fire("finale")
			end
		end
	end
	local eye = Sight.look()
	local body = feet()
	if now - sorted > SORT then
		sorted = now
		sort(body or eye, time)
	end
	local still = Motion.still()
	spinning = not (lowDetail and spinning) -- every other frame is enough there
	local turn = if still then 0 else (time * 2.6) % (2 * math.pi)
	for _, token in live do
		local kind = token.kind
		if token.body or body then
			local since = time - token.at
			if body and since >= 0 and ((token.ground - body) * FLAT).Magnitude < Rain.touch then
				catch(token, now)
				continue
			end
			local shown = token.body
			if shown then
				local fall = math.clamp(1 + since / DROP, 0, 1)
				if since >= 0 and not token.landed then
					token.landed = true
					if since < 0.5 and token.gap < HEAR then
						Bridge.soundAt:Fire(if kind == 1 then "tokenland" else "amberland", token.ground)
						if kind > 1 then
							Movers.ring(token.ground + Vector3.new(0, 0.4, 0), kind * 7, HONEY, 0.5, 0, 0.4)
						end
					end
				end
				if shown.mark then
					jackpot(token, shown.mark, time)
				end
				local at = token.ground + Vector3.new(0, HOVER[kind] + (1 - fall * fall) * HIGH, 0)
				local blink = Rain.kinds[kind].life - since < BLINK and math.floor(time * 5) % 2 == 0
				if since < -DROP or blink then
					move(shown, nil)
				elseif
					since < 0
					or not shown.shown
					or (spinning and token.gap < 90 and Sight.sees(at, 6))
				then
					local bob = if still then 0 else math.sin(time * 3 + token.id) * 0.35
					move(
						shown,
						CFrame.new(at + Vector3.new(0, bob, 0)) * CFrame.Angles(0, turn + token.id, 0)
					)
				end
			end
		end
	end
	for i = #flying, 1, -1 do
		local f = flying[i]
		local share = (now - f.since) / HOME
		if share >= 1 or not body then
			table.remove(flying, i)
			rest(f.body)
		else
			move(f.body, CFrame.new(f.from:Lerp(body, share)))
		end
	end
	for _, f in floats do
		if f.gui.Enabled then
			local age = now - f.since
			f.gui.StudsOffsetWorldSpace = Vector3.new(0, age * 6, 0)
			f.gui.Enabled = age < 0.8
		end
	end
	flush()
	send(now)
end

---------------------------------------------------------------- beginning and end

local function begin()
	local event = State.world.event
	if event.id ~= EVENT then
		if starts then
			starts = nil
			clear()
			for _, f in floats do
				f.gui.Enabled = false
			end
			flush()
			RainCard.hide()
			if not Calm.away and not Calm.learning() then
				Bridge.sound:Fire("rainend")
			end
		end
	elseif not starts then
		starts = event.endsAt - Events.byId[EVENT].duration
		own, combo, waveShown = 0, 0, 0
		RainCard.show(event.endsAt)
		if not Calm.away and event.endsAt - Clock.now() > Events.byId[EVENT].duration - 5 then
			Bridge.sound:Fire("rainstart")
		end
	end
end

function AmberRain.Start()
	folder = Instance.new("Folder")
	folder.Name = "AmberRain"
	folder.Parent = Workspace.CurrentCamera -- local, and never streamed
	Net.on("Rain", function(drops: buffer?, taken: buffer?)
		begin() -- the first packet may come before the state does
		if drops and starts and not Calm.learning() then
			for _, token in Logic.decode(drops) do
				local row: any = token
				row.ground = Vector3.new(token.x, 0, token.z)
				row.landed, row.announced, row.gap = false, false, 0
				live[token.id] = row
			end
		end
		if taken then
			for _, id in Logic.decodeIds(taken) do
				if live[id] then
					drop(live[id])
				end
			end
		end
	end)
	State.observe("me.settings.lowDetail", function(value)
		lowDetail = value == true
	end)
	State.observe("world.event.id", begin)
	RunService.Heartbeat:Connect(step)
end
return AmberRain
