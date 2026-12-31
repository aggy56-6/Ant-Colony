--!strict
-- Owns the ScreenGuis: mounts the HUD, opens one screen at a time, and shows toasts, dialogs and server effects.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local UI = Client.UI
local Bridge = require(Client.Bridge)
local Calm = require(Client.Calm)
local State = require(Client.State)
local Pointer = require(Client.World.Pointer)
local Buildings = require(Shared.Config.Buildings)
local Daily = require(Shared.Config.Daily)
local Materials = require(Shared.Config.Materials)
local Mutations = require(Shared.Config.Mutations)
local PlayGifts = require(Shared.Config.PlayGifts)
local Shop = require(Shared.Config.Shop)
local Territories = require(Shared.Config.Territories)
local Units = require(Shared.Config.Units)
local Net = require(Shared.Net)
local Format = require(Shared.Util.Format)
local GroupGift = require(Client.World.GroupGift)
local Actions = require(UI.Actions)
local Ascend = require(UI.Ascend)
local AllyRequests = require(UI.AllyRequests)
local BossFight = require(UI.BossFight)
local BuildingPanel = require(UI.BuildingPanel)
local Chat = require(UI.Chat)
local Facts = require(UI.Facts)
local GiftClock = require(UI.GiftClock)
local GroupCard = require(UI.GroupCard)
local Hud = require(UI.Hud)
local LandBack = require(UI.LandBack)
local Loot = require(UI.Loot)
local Model3D = require(UI.Model3D)
local Motion = require(UI.Motion)
local MutationTable = require(UI.MutationTable)
local Popups = require(UI.Popups)
local RainCard = require(UI.RainCard)
local Reveal = require(UI.Reveal)
local Store = require(UI.Store)
local SupercolonyInvites = require(UI.SupercolonyInvites)
local TrophyHunt = require(UI.TrophyHunt)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Welcome = require(UI.Welcome)
local Window = require(UI.Window)

local screens: { [string]: Window.Screen } = {}
for _, module in UI.Screens:GetChildren() do
	screens[module.Name] = (require :: any)(module)
end

local THINK = 0.25 -- seconds between two looks at what waits
local UIController = {}
local guis: { [string]: ScreenGui } = {}
local layers: { [string]: Frame } = {} -- scaled roots inside each ScreenGui
local hud: Hud.Hud? = nil
local toasts: Popups.Toasts? = nil
local window: Window.Window? = nil
local openName: string? = nil
local panel: (() -> ())? = nil
local panelUid: string? = nil
local playing = false -- one of the Ant Games has the screen
local away: Welcome.Summary? = nil -- being shown, so that turning the phone meanwhile does not lose it
local greeted = false -- once for each visit

local function newGui(name: string, order: number)
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.DisplayOrder = order
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
	guis[name] = gui
end

-- A root frame whose children are laid out in View's virtual pixels.
local function newLayer(name: string)
	local old = layers[name]
	if old then
		old:Destroy()
	end
	local scale = Instance.new("UIScale")
	scale.Scale = View.scale
	layers[name] = Ui.frame({
		Name = "Root",
		Size = UDim2.fromScale(1 / View.scale, 1 / View.scale),
		Parent = guis[name],
	}, { scale })
end

-- Cards that come by themselves, in the order they came: one at a time, each when the way is clear (Calm.free).
local busy: string? = nil -- the mode in the world, see Bridge.mode
local waiting: { () -> () } = {}
local function soon(show: () -> ())
	if #waiting == 0 and not playing and Calm.free() then
		show()
	else
		table.insert(waiting, show)
	end
end
local function think()
	-- behind a window or a card nothing of the yard can be used, by key neither
	ProximityPromptService.Enabled = window == nil and not Popups.busy() and not playing
	if #waiting > 0 and not playing and Calm.free() then
		(table.remove(waiting, 1) :: () -> ())()
	end
end

local function closePanel()
	if panel then
		panel()
	end
	panel, panelUid = nil, nil
end

local function select(uid: string?)
	if uid == panelUid then
		return
	end
	closePanel()
	if uid and State.me.buildings[uid] then
		panelUid = uid
		panel = BuildingPanel.open(layers.Hud, layers.Overlay, uid)
	end
end

local function open(name: string?, detail: any?)
	local screen = if name then screens[name] else nil
	if name and not screen then
		warn("[UI] no screen called " .. name)
		return
	end
	-- A detail that names a tab picks it; anything else is for the screen itself.
	local tab: string? = nil
	if screen and type(detail) == "string" then
		local tabs: { Window.Tab } = screen.tabs or {}
		for _, t in tabs do
			if t.id == detail then
				tab, detail = t.id, nil
			end
		end
	end
	if window then
		if name == openName and tab == nil and detail == nil then
			return
		elseif name == openName and tab and detail == nil then
			if tab ~= window.tab() then
				window.select(tab)
			end
			return
		end
		window.close(screen ~= nil)
	end
	if screen and name then
		if panelUid then
			Bridge.selected:Fire(nil)
		end
		openName = name
		window = Window.open(layers.Windows, screen, tab, detail, function()
			window, openName = nil, nil
			Motion.menu = false
		end)
		Motion.menu = true
		if name == "games" then
			Bridge.sound:Fire("gameopen")
		end
	end
end

local function welcome(summary: Welcome.Summary)
	away = summary
	Welcome.open(layers.Overlay, summary, function()
		away = nil
	end)
end

-- What happened while the player was away is part of the state, so it cannot come before anybody listens. Behind the
-- loading screen nobody would see it.
local function greet()
	local summary = State.me.derived.away
	if not summary or greeted then
		return
	end
	greeted = true
	local gui = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
	while gui:FindFirstChild("Loading") do
		task.wait(0.2)
	end
	welcome(summary) -- before anything else: what comes by itself waits for it
end

UIController.welcome = welcome -- for the previews and tests

-- The list with the most to scroll in the open window, and how much that is, in real pixels.
local function longest(): (ScrollingFrame?, number)
	local best: ScrollingFrame?, most = nil, 0
	for _, inst in layers.Windows:GetDescendants() do
		if inst:IsA("ScrollingFrame") then
			local list = inst :: ScrollingFrame
			local more = list.AbsoluteCanvasSize.Y - list.AbsoluteWindowSize.Y
			if more > most then
				best, most = list, more
			end
		end
	end
	return best, most
end

local function build()
	local reopen, tab = openName, if window then window.tab() else nil
	local read = 0 -- how far down its list the open window was, 0..1
	if window then
		local list, most = longest()
		read = if list then list.CanvasPosition.Y / most else 0
	end
	if window then
		window.close(true)
	end
	if panelUid then
		Bridge.selected:Fire(nil)
	end
	if hud then
		hud.destroy()
	end
	for _, name in { "Hud", "Windows", "Overlay" } do
		newLayer(name)
	end
	hud = Hud.mount(layers.Hud)
	toasts = Popups.toasts(layers.Overlay)
	if reopen then
		open(reopen, tab)
	end
	if window and read > 0 then
		local again = window
		task.spawn(function()
			RunService.Heartbeat:Wait() -- a list only knows how long it is once it was laid out
			local list, most = longest()
			if window == again and list then
				list.CanvasPosition = Vector2.new(list.CanvasPosition.X, read * most)
			end
		end)
	end
	if away then
		welcome(away)
	end
end

---------------------------------------------------------------- effects the interface answers

-- During the tutorial only what went wrong is said here: the card has the floor.
local function toast(kind: string, text: string)
	if kind == "war" and Calm.guided or kind == "reward" and Calm.opening() then
		return -- nobody is called away from a lesson
	elseif playing then
		Bridge.aside:Fire(kind, text)
	elseif
		toasts and (kind == "bad" or (tonumber(State.me.settings.tutorial) or 0) >= Facts.TUTORIAL_DONE)
	then
		toasts.show(kind, text)
	end
end

local handlers: { [string]: (any) -> () } = {
	queenRoll = function(roll)
		Reveal.play(layers.Overlay, roll)
	end,
	sale = function(sale)
		if not sale.auto and hud then
			hud.collect()
		end
		if sale.auto then
			toast("reward", `Auto Sell earned {Format.short(sale.total)} Sugar`)
		end
	end,
	captured = function(data)
		local def = Territories.byId[data.territory]
		if def then
			Bridge.sound:Fire("capture")
			toast("reward", `You captured {def.name}!`)
		end
	end,
	reinforcements = function(data)
		local def = Territories.byId[data.territory]
		if def then
			Bridge.sound:Fire("alarm")
			Bridge.sound:Fire("horn", 0.7)
			if Calm.learning() then
				return -- the card of the tutorial says it
			end
			local lead = if data.elite then `, led by an elite {Units.byId[data.unit].name}` else ""
			local waves = if data.left == 1 then "wave" else "waves"
			toast(
				"bad",
				if data.left == 0
					then `Last wave at {def.name}! {data.count} bugs{lead}`
					else `{data.count} bugs attack at {def.name}{lead}! {data.left} more {waves} after this`
			)
		end
	end,
	tribute = function(data)
		toast("reward", `Your share of {data.from}'s sales: {Format.short(data.amount)} Sugar`)
	end,
	mutation = function(data)
		local b = State.me.buildings[data.uid]
		local mutation = Mutations.byId[data.mutation]
		Bridge.sound:Fire("mutate")
		if b and mutation then
			local def = Buildings.get(b.id)
			local change = ""
			if def.unit then
				local health = Units.byId[def.unit].hp
				change = `Health {Format.short(health)} to {Format.short(health * mutation.soldiers)}`
			elseif (tonumber(data.from) or 0) > 0 then
				local goods = Materials.byId[def.material :: string].name
				change = `{Format.short(data.from * 60)} to {Format.short(data.to * 60)} {goods} a minute`
			end
			toast("reward", `Your {def.name} is now {Facts.mutated(def, mutation)}!`)
			if change ~= "" then
				toast("reward", `{change}, for good!`)
			end
		end
	end,
	autoBuy = function(bought: { [string]: number })
		for id, count in bought do
			toast("good", `Runners bought {count}x {Buildings.get(id).name}`)
		end
	end,
	allyRequest = function(data)
		AllyRequests.add(data.from)
		if hud then
			hud.allyAsked()
		end
	end,
	supercolonyInvite = SupercolonyInvites.add,
	bossDefeated = function(data)
		local got: { Popups.Reward } = { { icon = "amber", text = `+{data.amber}` } }
		if data.first then
			table.insert(got, { icon = "amber", text = `+{data.first} first win` })
		end
		if data.sugar then
			table.insert(got, { icon = "sugar", text = `+{Format.short(data.sugar)}` })
		end
		soon(function()
			Popups.rewards(
				layers.Overlay,
				"Boss down!",
				"queens",
				`You dealt {BossFight.share(data.share)}. The more you deal, the more Amber!`,
				got,
				"bossshare"
			)
		end)
	end,
	rivalBeaten = function(data)
		if busy == "watch" then
			Bridge.cancel:Fire() -- the fight is won: not minutes later, when the mound may be lost again
		end
		soon(function()
			Popups.rewards(layers.Overlay, "Rival beaten!", "swarm", `You took {data.name}'s mound!`, {
				{ icon = "sugar", text = `+{Format.short(data.sugar)}` },
				{ icon = "amber", text = `+{data.amber}` },
				{
					icon = `m:{Buildings.get(data.building).material}`,
					text = Buildings.get(data.building).name,
				},
			})
		end)
	end,
	rainOver = function(over)
		soon(function()
			RainCard.result(layers.Overlay, over)
		end)
	end,
	prestige = function(data)
		Bridge.open:Fire(nil)
		Bridge.warCamera:Fire(false)
		Ascend.play(function()
			return layers.Overlay
		end, data.level)
	end,
	purchase = function(key: string)
		Bridge.sound:Fire("purchase")
		if hud then
			hud.collect()
		end
		local product = Store.product(key)
		if product.group == "bundle" then
			Loot.show(layers.Overlay, {
				title = product.name,
				icon = "starter",
				intro = "All yours! The buildings are in your Stash.",
				haul = Loot.ofPack(product),
			})
		end
	end,
}

-- Whoever picks patches wants land; only the sign at the edge, which one may press by mistake, asks first.
local function landTapped(cx: number, cz: number, price: number, ask: boolean?)
	local function claim()
		Actions.send(nil, function()
			Bridge.sound:Fire("place")
		end, "BuyLand", cx, cz)
	end
	if not ask then
		claim()
		return
	end
	Popups.confirm(layers.Overlay, {
		title = "Dig further?",
		icon = "shovel",
		text = `Claim this patch of ground for {Format.short(price)} Sugar?`,
		yes = "Claim it",
		onYes = claim,
	})
end

function UIController.Init()
	newGui("Hud", 1)
	newGui("Windows", 10)
	newGui("Overlay", 20)
	Bridge.toast:Connect(toast)
	Net.on("Toast", function(kind: string, text: string)
		if kind == "bad" or not Calm.opening() then -- news of the yard; what answers a press comes from Bridge.toast
			toast(kind, text)
		end
	end)
	Net.on("Effect", function(name: string, data: any)
		local handler = handlers[name]
		if handler and hud then
			handler(data)
		end
	end)
end

function UIController.Start()
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false) -- the hotbar takes its place and its number keys
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false) -- it would lie over the gifts and counters
	end)
	task.spawn(Chat.close)
	GuiService.AutoSelectGuiEnabled = false
	-- What a gamepad has focused: a thick moving rim instead of the thin default box.
	local ring = Ui.frame({ Name = "Focus", Size = UDim2.fromScale(1, 1) }, { Ui.glow(5, "gold") });
	((Players.LocalPlayer :: Player):WaitForChild("PlayerGui") :: PlayerGui).SelectionImageObject = ring
	View.update(guis.Hud.AbsoluteSize)
	Model3D.preload()
	State.observe("me.settings.lowDetail", function(value)
		Motion.plain = value == true
	end)
	build()
	State.observe("me.derived.away", greet)
	TrophyHunt.watch()
	-- Rebuild once a resize settles, not on every frame of a drag.
	local ticket = 0
	local function resized()
		ticket += 1
		local mine = ticket
		task.delay(0.2, function()
			if mine == ticket and View.update(guis.Hud.AbsoluteSize) then
				build()
			end
		end)
	end
	guis.Hud:GetPropertyChangedSignal("AbsoluteSize"):Connect(resized)
	UserInputService:GetPropertyChangedSignal("TouchEnabled"):Connect(resized)
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(resized) -- Roblox's buttons came, or grew

	-- The view alone, for whoever aims or watches; and a beginner with a building in the hand has one thing to press.
	local function clear()
		guis.Hud.Enabled = busy ~= "spell"
			and busy ~= "watch"
			and busy ~= "land"
			-- a beginner has one button then, and a phone looks at the land from above
			and not (busy == "place" and Calm.learning())
			and not ((busy == "place" or busy == "move") and Pointer.kind() == "touch")
			and guis.Windows.Enabled
	end
	Bridge.cinema:Connect(function(on: boolean)
		for _, name in { "Hud", "Windows", "Overlay" } do
			guis[name].Enabled = not on
		end
		if not on then
			build() -- so it swings in now, not unseen behind the film
		end
	end)
	-- Aiming a spell or watching an army needs the whole view; its own bar has all there is to press.
	Bridge.mode:Connect(function(mode: string?)
		busy = mode
		clear()
	end)
	Bridge.play:Connect(function(on: boolean)
		playing = on
		for _, name in { "Hud", "Windows", "Overlay" } do
			guis[name].Enabled = not on
		end
	end)
	Bridge.gift:Connect(function(gift: any)
		local items: { Popups.Reward } = { { icon = "amber", text = `+{gift.amber}` } }
		for id, count in gift.buildings do
			table.insert(items, {
				icon = Buildings.get(id).unit and "soldier" or "home",
				text = `{count}x {Buildings.get(id).name}`,
			})
		end
		for key, seconds in gift.boosts do
			for _, boost in Shop.boosts do
				if boost.key == key then
					table.insert(items, { icon = boost.icon, text = `2x for {Format.time(seconds)}` })
				end
			end
		end
		Popups.rewards(
			layers.Overlay,
			"Free gift!",
			"gift",
			"Amber is for queens! Goals and quests bring more.",
			items
		)
	end)
	Bridge.groupGift:Connect(function(got: any)
		if got then
			soon(function()
				GroupCard.reward(layers.Overlay, got)
			end)
		elseif not Calm.covered(true) then
			GroupCard.ask(layers.Overlay, function()
				GroupGift.open(true)
			end)
		end
	end)
	Bridge.landBack:Connect(function(closed: () -> ())
		LandBack.open(layers.Overlay, closed)
	end)
	Bridge.playGift:Connect(function(index: number, haul: any)
		local following: number? = nil -- the claim itself may not have arrived in the state yet
		for i in PlayGifts.list do
			if i ~= index and not following and not PlayGifts.claimed(State.me, i) then
				following = i
			end
		end
		Loot.show(layers.Overlay, {
			title = "Play gift!",
			icon = "gift",
			intro = if haul.eggs
				then "A queen waits inside! Hatch her at your Queen's Court."
				elseif following and PlayGifts.ready(State.me, following) then "Another one is ready!"
				elseif following then `Keep playing! Next gift in {Format.time(GiftClock.left(following))}.`
				else "That was the last one today. New gifts come tomorrow!",
			haul = haul,
		})
	end)
	Bridge.daily:Connect(function(index: number, haul: any, have: number?)
		local intro = "Thanks for coming by today!"
		local info = Daily.days[index]
		if have then
			local def = Buildings.get(info.building :: string)
			intro = if not haul.buildings
				then `You have all {have} of the {def.name}, so here is Amber!`
				elseif have == def.limit then `That makes all {have}! It is waiting in your Stash.`
				else `Number {have} of {def.limit}! It is waiting in your Stash.`
		elseif haul.buildings then
			intro = "It is waiting in your Stash."
		end
		Loot.show(layers.Overlay, {
			title = `Day {index}!`,
			icon = "calendar",
			intro = intro,
			haul = haul,
			tomorrow = index % #Daily.days + 1,
		})
	end)
	Bridge.open:Connect(open)
	Bridge.selected:Connect(select)
	Bridge.territoryTapped:Connect(function(id: string)
		open("colony", id)
	end)
	Bridge.landTapped:Connect(landTapped)
	Bridge.mutations:Connect(function()
		MutationTable.explain(layers.Overlay)
	end)
	Bridge.ask:Connect(function(question: Popups.Question)
		Popups.confirm(layers.Overlay, question)
	end)
	task.spawn(function()
		while true do
			task.wait(THINK)
			think()
		end
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject)
		if playing then
			return
		elseif input.KeyCode == Enum.KeyCode.Escape then
			Popups.back() -- Roblox's menu opens as well
		elseif input.KeyCode == Enum.KeyCode.ButtonB then
			if Popups.back() then
				return -- what is on top goes first
			elseif window then
				Bridge.open:Fire(nil)
			elseif GuiService.SelectedObject then
				GuiService.SelectedObject = nil :: any -- back to walking around
			end
		elseif input.KeyCode == Enum.KeyCode.ButtonSelect and not window and layers.Hud then
			-- the way into the HUD without a mouse; the same button leaves it
			if GuiService.SelectedObject then
				GuiService.SelectedObject = nil :: any
			else
				GuiService:Select(layers.Hud)
				Bridge.did:Fire("pad")
			end
		end
	end)
end
return UIController
