-- Gives draw.mjs to the browser and saves the pictures it sends back. draw.ps1 starts it.
--   lune run tools/trailer/draw/serve <out folder> <port>
local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local task = require("@lune/task")
local out, port = process.args[1], tonumber(process.args[2]) :: number
local HERE = "tools/trailer/draw/"
local KINDS = { html = "text/html", mjs = "text/javascript", png = "image/png" }

local function folder(path: string)
	if not fs.isDir(path) then
		fs.writeDir(path)
	end
end
folder(out)

local function answer(request: any): any
	local path = string.sub(request.path, 2)
	if string.find(path, "..", 1, true) or not string.match(path, "^[%w_/%.]+$") then
		return { status = 400, body = "" }
	end
	if request.method == "POST" then
		if path == "done" or path == "failed" then
			print(if path == "done" then "drawn" else "FAILED " .. tostring(request.body))
			task.delay(0.2, function()
				process.exit(if path == "done" then 0 else 1)
			end)
			return { status = 200, body = "" }
		end
		local dir = string.match(path, "^(.*)/")
		if dir then
			folder(out .. "/" .. dir)
		end
		fs.writeFile(out .. "/" .. path, request.body)
		return { status = 200, body = "" }
	end
	local kind = string.match(path, "%.(%w+)$")
	local file = if kind == "png" then out .. "/" .. path else HERE .. path
	if not kind or not fs.isFile(file) then
		return { status = 404, body = "" }
	end
	return {
		status = 200,
		headers = { ["content-type"] = KINDS[kind] or "text/plain" },
		body = fs.readFile(file),
	}
end
net.serve(port, { address = "http://127.0.0.1", handleRequest = answer })
