--!strict
local Host = require(script.Parent.Host)
local Game = {}
function Game.start(_run: Host.Run, _host: Host.Host): Host.Playing
	return { stop = function() end }
end
return Game
