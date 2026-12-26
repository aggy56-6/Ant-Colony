--!strict
-- Commands for trying late-game content quickly. As chat commands they exist in Studio only: type /dev for the list.
-- In the real game the owner reaches them through AdminService, which checks who is asking.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local Players = game:GetService("Players")
local Shared = ReplicatedStorage.Shared
local Buildings = require(Shared.Config.Buildings)
local Eggs = require(Shared.Config.Eggs)
local Events = require(Shared.Config.Events)
local Game = require(Shared.Config.Game)
local Research = require(Shared.Config.Research)
local Grid = require(Shared.Logic.Grid)
local Clock = require(Shared.Util.Clock)
local Template = require(script.Parent.Parent.Data.Template)
local Bus = require(script.Parent.Parent.Bus)
local BonusService = require(script.Parent.BonusService)
local BotService = require(script.Parent.BotService)
local BuildingService = require(script.Parent.BuildingService)
local ColonyService = require(script.Parent.ColonyService)
local EventService = require(script.Parent.EventService)
local MinigameService = require(script.Parent.MinigameService)
local GroupGiftService = require(script.Parent.GroupGiftService)
local MemberService = require(script.Parent.MemberService)
local PrestigeService = require(script.Parent.PrestigeService)
local ProtectionService = require(script.Parent.ProtectionService)
local RaidService = require(script.Parent.RaidService)
type Colony = ColonyService.Colony

local SUFFIX = { k = 1e3, m = 1e6, b = 1e9, t = 1e12 } :: { [string]: number }
local function amount(text: string?): number?
	local digits, suffix = string.match(string.lower(text or ""), "^([%d%.]+)([kmbt]?)$")
	local value = tonumber(digits or "")
	return if value then value * (SUFFIX[suffix or ""] or 1) else nil
end

local restarting: { [Colony]: boolean } = {}
local rushing: { [Colony]: boolean } = {}
local COMMANDS: { [string]: { help: string, run: (Colony, { string }) -> string } } = {
	sugar = {
		help = "/sugar 5m",
		run = function(colony, args)
			local n = amount(args[1])
			if not n then
				return "Try /sugar 5m"
			end
			colony:give("sugar", n)
			return `+{args[1]} Sugar`
		end,
	},
	amber = {
		help = "/amber 500",
		run = function(colony, args)
			local n = amount(args[1])
			if not n then
				return "Try /amber 500"
			end
			colony:give("amber", math.floor(n))
			return `+{args[1]} Amber`
		end,
	},
	drop = {
		help = "/drop (amber falls on your land)",
		run = function(colony)
			return if BonusService.drop(colony) then "Look for the glow" else "No free ground"
		end,
	},
	item = {
		help = "/item mantis_shrine 2",
		run = function(colony, args)
			if not Buildings.byId[args[1] or ""] then
				return "Unknown building id; see src/shared/Config"
			end
			local n = math.clamp(math.floor(tonumber(args[2]) or 1), 1, 50)
			BuildingService.addItem(colony, args[1], n)
			return `+{n} {Buildings.byId[args[1]].name}`
		end,
	},
	fresh = {
		help = "/fresh (start over at the next join)",
		run = function(colony)
			restarting[colony] = true
			return "Leave and join again to start as a new player"
		end,
	},
	land = {
		help = "/land (whole plot)",
		run = function(colony)
			for cx = 0, Grid.CHUNKS - 1 do
				for cz = 0, Grid.CHUNKS - 1 do
					local key = `{cx},{cz}`
					if not colony.data.land[key] then
						BuildingService.openLand(colony, cx, cz)
					end
				end
			end
			return "The whole plot is yours"
		end,
	},
	learn = {
		help = "/learn (all research)",
		run = function(colony)
			-- goes through the normal completion path, so every unlock and bonus applies as in play
			local active = {}
			for _, def in Research.list do
				if not colony.data.research.done[def.id] then
					active[def.id] = Clock.now()
				end
			end
			colony:set({ "research", "active" }, active)
			return "Learning everything"
		end,
	},
	rush = {
		help = "/rush (toggle instant building)",
		run = function(colony)
			rushing[colony] = not rushing[colony]
			colony:setSource(
				"dev",
				if rushing[colony] then { { stat = "build.speed", op = "mult", value = 1e6 } } else {}
			)
			return if rushing[colony] then "Rush on" else "Rush off"
		end,
	},
	bots = {
		help = "/bots add | remove | 0-3 | auto | raid | push",
		run = function(colony, args)
			local word = args[1]
			if word == "raid" or word == "push" then
				colony:set({ "settings", "tutorial" }, 100)
				ProtectionService.set(colony, 0)
				-- it is sized by the player's strength, which is looked at every few seconds
				task.delay(6, function()
					if not RaidService.now(colony, word == "push") then
						colony:toast("info", "Nobody can raid you now: get soldiers and land")
					end
				end)
				return "Your protection is over. Here they come"
			elseif word == "auto" then
				BotService.set(nil)
				return "Wild colonies come and go by themselves"
			end
			local n = if word == "add"
				then BotService.count() + 1
				elseif word == "remove" then BotService.count() - 1
				else tonumber(word)
			if not n then
				return "Try /bots add"
			end
			BotService.set(math.clamp(math.floor(n), 0, Game.MAX_PLAYERS))
			return `{BotService.count()} wild colonies here`
		end,
	},
	gift = {
		help = "/gift (the group gift is ready)",
		run = function(colony)
			GroupGiftService.ready(colony)
			return "The gift beside your gate is ready"
		end,
	},
	member = {
		help = "/member on, /member off",
		run = function(colony, args)
			if args[1] ~= "on" and args[1] ~= "off" then
				return "Try /member on"
			end
			MemberService.pretend(colony, args[1] == "on")
			return `Member benefits {args[1]}`
		end,
	},
	prestige = {
		help = "/prestige (start over, one level higher)",
		run = function(colony)
			colony:set({ "settings", "tutorial" }, 100)
			local ok, result = PrestigeService.perform(colony, true)
			return if ok then `Prestige {(result :: any).level}` else tostring(result)
		end,
	},
	egg = {
		help = "/egg silver | golden | diamond",
		run = function(colony, args)
			local kind = args[1] or ""
			if not Eggs.byId[kind] then
				return "Try /egg silver"
			end
			colony:set({ "eggs", kind }, (colony.data.eggs[kind] or 0) + 1)
			return `One more {Eggs.byId[kind].name}`
		end,
	},
	shield = {
		help = "/shield 10 | off (minutes of new-player protection)",
		run = function(colony, args)
			local minutes = if args[1] == "off" then 0 else tonumber(args[1])
			if not minutes then
				return "Try /shield 10"
			end
			minutes = math.clamp(minutes, 0, 600)
			ProtectionService.set(colony, minutes * 60)
			return if minutes > 0
				then `Protected for {minutes} minutes of play`
				else "Your protection is over"
		end,
	},
	games = {
		help = "/games (every game at the ant mound is ready again)",
		run = function(colony)
			MinigameService.rest(colony)
			return "All games are ready"
		end,
	},
	event = {
		help = "/event mantis | stop",
		run = function(_, args)
			if args[1] == "stop" then
				EventService.finish()
				return "Event over"
			elseif not Events.byId[args[1] or ""] then
				local ids = {}
				for _, def in Events.list do
					table.insert(ids, def.id)
				end
				return "Events: " .. table.concat(ids, ", ")
			end
			EventService.finish()
			EventService.begin(args[1])
			return "Started"
		end,
	},
}

local DevService = {}

-- Runs a command on a colony; its answer, or nil when there is no such command. Whoever calls this has checked the right to.
function DevService.perform(colony: Colony, name: string, args: { string }): string?
	local command = COMMANDS[name]
	return if command then command.run(colony, args) else nil
end

function DevService.run(player: Player, text: string)
	local colony = ColonyService.get(player)
	local words = string.split(string.lower(text), " ")
	local name = string.sub(table.remove(words, 1) or "", 2)
	local command = COMMANDS[name]
	if not colony then
		return
	elseif command then
		colony:toast("info", command.run(colony, words))
	else
		local help = {}
		for _, c in COMMANDS do
			table.insert(help, c.help)
		end
		table.sort(help)
		colony:toast("info", table.concat(help, "   "))
	end
end

function DevService.Start()
	Bus.leaving:Connect(function(colony: Colony)
		rushing[colony] = nil
		if restarting[colony] then
			restarting[colony] = nil
			local data: { [string]: any } = colony.data :: any
			for key, value in Template.new(Clock.now()) :: any do
				data[key] = value
			end
		end
	end)
	if not RunService:IsStudio() then
		return
	end
	local names = { "dev" }
	for name in COMMANDS do
		table.insert(names, name)
	end
	for _, name in names do
		local command = Instance.new("TextChatCommand")
		command.Name = "Dev_" .. name
		command.PrimaryAlias = "/" .. name
		command.Triggered:Connect(function(source: TextSource, text: string)
			local player = Players:GetPlayerByUserId(source.UserId :: any)
			if player then
				DevService.run(player, text)
			end
		end)
		command.Parent = TextChatService
	end
end
return DevService
