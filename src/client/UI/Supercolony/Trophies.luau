--!strict
-- What trophies are, how to win them, and what there is to win in this yard right now.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Config = require(Shared.Config.Supercolony)
local Logic = require(Shared.Logic.Supercolony)
local Net = require(Shared.Net)
local Types = require(Shared.Types)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Art = require(UI.Art)
local Theme = require(UI.Theme)
local TrophyHunt = require(UI.TrophyHunt)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)
local Common = require(script.Parent.Common)

local GAP = 14
local SECTION = 40
local FACT = 34
local FRESH = 60 -- seconds a place in the rankings is good for

-- The place in the rankings, as last heard. The server is asked at most once a minute.
local ranked = { id = "", at = -math.huge, text = "" }

local function pending(): number
	local n = 0
	for _, batch in State.me.supercolony.outbox do
		n += batch.trophies
	end
	return n
end

-- The count, the way to the next member limit and the place in the rankings. Returns what keeps the last line current.
local function head(ctx: Window.Context, doc: Types.Supercolony, page: Frame, height: number): () -> ()
	local upright = View.upright -- the place in the rankings is under the count then
	local left, right = height + 14, if upright then 180 else 200
	local card = Art.banner({ width = ctx.width - 10, height = height })
	card.Position = UDim2.fromOffset(5, 5)
	card.Parent = page
	Art.hole("trophy", height, height, nil, { ZIndex = 4, Parent = card })
	Ui.fit(`{Format.commas(doc.trophies)} trophies`, 34, {
		Position = UDim2.fromOffset(left, 8),
		Size = if upright then UDim2.new(1, -left - right, 0, 40) else UDim2.new(0.5, -left, 0, 40),
		TextColor3 = Theme.amber,
		ZIndex = 4,
		Parent = card,
	})
	local nextSize = Config.nextSize(doc.trophies)
	Art.meter(Theme.light, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, left, 1, -14),
		Size = UDim2.new(1, -left - right, 0, 36),
		ZIndex = 4,
		Parent = card,
	}, 19).set(
		if nextSize then doc.trophies / nextSize.trophies else 1,
		if nextSize
			then `{Format.short(doc.trophies)} / {Format.short(nextSize.trophies)} for {nextSize.members} members`
			else `Room for {Config.size(doc.trophies)} members, the most there is`
	)
	local note = Ui.fit("", 21, {
		TextColor3 = Theme.textDim,
		Position = if upright then UDim2.fromOffset(left, 50) else UDim2.new(0.5, 0, 0, 14),
		Size = if upright then UDim2.new(1, -left - right, 0, 28) else UDim2.new(0.5, -right, 0, 28),
		TextXAlignment = if upright then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right,
		ZIndex = 4,
		Parent = card,
	})
	Ui.button("Rankings", "dew", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(if upright then 152 else 164, View.touch),
		ZIndex = 4,
		Parent = card,
	}, function()
		ctx.select("find")
	end).setTint("plum")
	return function()
		local n = pending()
		note.Text = if n > 0
			then `+{n} of yours on the way, up to a minute`
			elseif ranked.id == doc.id then ranked.text
			else ""
	end
end

local function facts(list: { Config.Fact }, y: number, parent: Instance)
	for i, fact in list do
		Art.hole(
			fact.icon,
			28,
			28,
			nil,
			{ Position = UDim2.fromOffset(12, y + 2 + (i - 1) * FACT), Parent = parent }
		)
		Ui.fit(fact.text, 22, {
			Position = UDim2.fromOffset(48, y + 2 + (i - 1) * FACT),
			Size = UDim2.new(1, -60, 0, 28),
			TextColor3 = Theme.textDim,
			Parent = parent,
		})
	end
end

-- Upright both lists are one under the other in the same scroll `flow`, which starts with the one of this yard.
local function listOf(flow: ScrollingFrame, order: number, title: string, width: number): Frame
	Art.section(title, nil, { LayoutOrder = order, Size = UDim2.fromOffset(width, 36), Parent = flow }, 224)
	return Ui.frame({ LayoutOrder = order + 1, Size = UDim2.fromOffset(width, 0), Parent = flow }, {
		Ui.list("y", 14),
	})
end

local function ways(page: Frame, y: number, width: number, flow: ScrollingFrame?)
	local tallest = 0
	local listing: GuiObject
	if flow then
		listing = listOf(flow, 10, "How to win them", width)
	else
		Art.section("How to win them", nil, {
			Position = UDim2.fromOffset(0, y),
			Size = UDim2.fromOffset(width, 36),
			Parent = page,
		}, 224)
		listing = Ui.scroll({
			Position = UDim2.fromOffset(0, y + SECTION),
			Size = UDim2.new(0, width, 1, -y - SECTION),
			Parent = page,
		}, { Ui.list("y", 14), Ui.pad(5, 14, 8, 5) })
	end
	local function card(order: number, icon: string, title: string, list: { Config.Fact })
		local tall = 58 + #list * FACT
		tallest += tall + 14
		local plate = Ui.card({
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, tall),
			BackgroundColor3 = Art.earth,
			Parent = listing,
		})
		Art.hole(icon, 44, 44, nil, { Parent = plate })
		Ui.fit(title, 27, {
			Position = UDim2.fromOffset(56, 5),
			Size = UDim2.new(1, -68, 0, 34),
			Parent = plate,
		})
		facts(list, 50, plate)
	end
	for i, way in Config.ways do
		card(i, way.icon, way.title, way.facts)
	end
	card(100, "gift", "What they are for", Config.uses)
	if flow then
		listing.Size = UDim2.fromOffset(width, tallest)
	end
end

-- One thing to win trophies from: a bar for what is left today, or a note why there is nothing right now.
type Entry = {
	id: string,
	picture: (tall: number) -> GuiObject,
	title: string,
	left: number,
	cap: number,
	note: string?,
	go: string?, -- place on the war map
	verb: string,
}

local function entries(): { Entry }
	local out: { Entry } = {}
	for _, rival in TrophyHunt.rivals() do
		local open = rival.left > 0 and not rival.ally and not rival.parted and not rival.safe
		table.insert(out, {
			id = rival.id,
			picture = function(_)
				return Common.crest(rival.color, rival.emblem, View.touch + 2)
			end,
			title = `[{rival.tag}] {rival.name}`,
			left = rival.left,
			cap = Config.VICTIM_CAP,
			note = if rival.ally
				then "Your ally. Allies don't fight"
				elseif rival.parted then "Was in your clan lately. No trophies"
				elseif rival.safe then (if State.me.derived.protectedUntil
					then "Not while you're protected"
					else "New here: safe for now")
				elseif not open then "All won for today. More tomorrow!"
				elseif rival.away then "No soldiers right now"
				else nil,
			go = if open then rival.home else nil,
			verb = "Attack",
		})
	end
	local left = Logic.extraLeft(State.me.supercolony, Clock.now())
	local spent = if State.me.derived.protectedUntil
		then "Not while you're protected"
		elseif left == 0 then "All won for today. More tomorrow!"
		else nil
	for _, way in Config.ways do
		if not way.pays then
			continue
		end
		local boss = way.id == "bosses"
		local live = if boss then State.world.boss else nil
		local pay = if live then Logic.bossPay(live.unit) else 0
		table.insert(out, {
			id = way.id,
			picture = function(tall)
				return Art.hole(way.icon, tall, tall)
			end,
			title = if live then live.name else way.title,
			left = left,
			cap = Config.EXTRA_CAP,
			note = spent
				or (if live then `Help beat it for {pay}` elseif boss then "No boss right now" else nil),
			go = if spent or (boss and not live) then nil elseif boss then "picnic" else "",
			verb = if boss then "Attack" else "Map",
		})
	end
	return out
end

type Row = { root: Frame, bar: Ui.Bar, key: string }

-- Returns what keeps the list current.
local function yard(page: Frame, x: number, y: number, width: number, flow: ScrollingFrame?): () -> ()
	local listing: GuiObject
	if flow then
		listing = listOf(flow, 1, "In this yard now", width)
	else
		Art.section("In this yard now", nil, {
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(width, 36),
			Parent = page,
		}, 224)
		listing = Ui.scroll({
			Position = UDim2.fromOffset(x, y + SECTION),
			Size = UDim2.new(0, width, 1, -y - SECTION),
			Parent = page,
		}, { Ui.list("y", 14), Ui.pad(5, 14, 8, 5) })
	end
	local rowWidth, rowHeight = if flow then width else width - 18, View.touch + 26
	local quiet = Ui.frame({
		Name = "Quiet",
		Size = UDim2.new(1, 0, 0, 68),
		BackgroundColor3 = Art.earth,
		Parent = listing,
	})
	for i, text in { "No rivals in this yard right now. They come and go!", "Until then, win these:" } do
		Ui.fit(text, 22, {
			TextColor3 = if i == 1 then Theme.text else Theme.textDim,
			Position = UDim2.fromOffset(12, 6 + (i - 1) * 28),
			Size = UDim2.new(1, -24, 0, 28),
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = quiet,
		})
	end

	local rows: { [string]: Row } = {}
	local function add(entry: Entry, key: string): Row
		local textLeft = rowHeight + 10
		local room = textLeft + (if entry.go then 148 else 18)
		local tall = math.max(32, Ui.room(entry.title, rowWidth - room)) -- a second line for long names
		local bar = Art.meter(Theme.light, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, textLeft, 1, -12),
			Size = UDim2.new(1, -room, 0, 36),
			Visible = entry.note == nil,
		}, 18)
		local root = Art.row(
			nil,
			rowWidth,
			rowHeight,
			entry.picture(rowHeight),
			{ Name = entry.id, Parent = listing },
			{
				Ui.fit(entry.title, 26, {
					Position = UDim2.new(0, textLeft, 0.5, -1 - tall),
					Size = UDim2.new(1, -room, 0, tall),
				}) :: GuiObject,
				bar.root,
				Ui.fit(entry.note or "", 21, {
					TextColor3 = Theme.textDim,
					Position = UDim2.new(0, textLeft, 0.5, 4),
					Size = UDim2.new(1, -room, 0, 27),
				}),
			}
		)
		local go = entry.go
		if go then
			Ui.button(entry.verb, if entry.verb == "Map" then "bark" else "leaf", {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -10, 0.5, 0),
				Size = UDim2.fromOffset(126, View.touch),
				Parent = root,
			}, function()
				Bridge.open:Fire("colony", if go == "" then nil else go)
			end)
		end
		return { root = root, bar = bar, key = key }
	end
	return function()
		quiet.Visible = #TrophyHunt.rivals() == 0
		local here: { [string]: boolean } = {}
		local long = if quiet.Visible then 68 + 14 else 0
		for i, entry in entries() do
			here[entry.id] = true
			long += rowHeight + 14
			-- A battle takes several a second: only the bar moves, the button stays under the player's thumb.
			local key = `{entry.title} {entry.note} {entry.go}`
			local old = rows[entry.id]
			local row = if old and old.key == key then old else add(entry, key)
			if old and old ~= row then
				old.root:Destroy()
			end
			rows[entry.id] = row
			row.root.LayoutOrder = i
			row.bar.set(entry.left / entry.cap, `{entry.left} left today`)
		end
		for id, row in rows do
			if not here[id] then
				row.root:Destroy()
				rows[id] = nil
			end
		end
		if flow then
			listing.Size = UDim2.fromOffset(width, long)
		end
	end
end

local function askPlace(doc: Types.Supercolony, done: () -> ())
	if ranked.id == doc.id and os.clock() - ranked.at < FRESH then
		return
	end
	task.spawn(function()
		local ok, answer = Net.request("BrowseSupercolonies")
		if not ok then
			return
		end
		local top: { Types.SupercolonySummary } = answer.top or {}
		local text = `Not among the best {Config.RANKING_ROWS} yet`
		for i, s in top do
			if s.id == doc.id then
				text = `Place {i} in the rankings`
			end
		end
		ranked = { id = doc.id, at = os.clock(), text = text }
		done()
	end)
end

return function(ctx: Window.Context)
	Bridge.did:Fire("trophies")
	local paints: { () -> () } = {}
	local dirty = true
	local function soon()
		dirty = true
	end
	Common.pages(ctx, function(page, doc)
		paints = {}
		if not doc then
			Common.empty(ctx, page, "trophy", "Supercolonies win trophies from rivals, land and bosses.")
			return
		end
		local height = View.touch + (if View.upright then 62 else 36)
		local y = height + 14
		local width = math.floor(ctx.width * 0.44)
		local note = head(ctx, doc, page, height)
		if View.upright then
			local flow = Ui.scroll({
				Position = UDim2.fromOffset(0, y),
				Size = UDim2.new(1, 0, 1, -y),
				Parent = page,
			}, { Ui.list("y", 6), Ui.pad(0, 5, 8, 5) })
			ways(page, y, ctx.width - 24, flow)
			paints = { note, yard(page, 0, y, ctx.width - 24, flow) }
			soon()
			askPlace(doc, soon)
			return
		end
		ways(page, y, width)
		paints = { note, yard(page, width + GAP, y, ctx.width - width - GAP) }
		soon()
		askPlace(doc, soon)
	end)
	for _, path in
		{
			"me.supercolony",
			"me.derived.parted",
			"world.plots",
			"world.allies",
			"world.leaders",
			"world.boss",
		}
	do
		ctx.observe(path, soon)
	end
	ctx.tick(function()
		if dirty then
			dirty = false
			for _, paint in paints do
				paint()
			end
		end
	end)
end
