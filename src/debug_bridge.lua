-- Debug bridge: a localhost TCP server that lets a tool outside the game
-- (tools/mcp_bridge, an MCP server for Claude) look at and drive the live
-- game. It is off unless the game is started with --bridge, and it only
-- listens on 127.0.0.1, because "eval" runs any Lua it is sent.
--
-- Protocol: one JSON object per line each way.
--   request  {"id":1,"cmd":"eval","code":"return game.fieldId"}
--   reply    {"id":1,"ok":true,"result":...}  or  {"id":1,"ok":false,"error":"..."}
-- Commands are listed in Bridge.commands below and in docs/tools/mcp-bridge.md.
--
-- Everything runs on the main thread from love.update, between sim steps,
-- so a command sees the world in a consistent state.

local Bridge = { port = 7777, paused = false, pendingSteps = 0 }

local socket
local server
local clients = {}
local waiting = {}      -- replies held until the next frame is drawn (screenshots)

---------------------------------------------------------------------------
-- JSON (small, enough for this protocol)
---------------------------------------------------------------------------

local escapes = { ['"'] = '\\"', ['\\'] = '\\\\', ['\b'] = '\\b', ['\f'] = '\\f', ['\n'] = '\\n', ['\r'] = '\\r', ['\t'] = '\\t' }

local function encodeString(s)
	return '"' .. s:gsub('[%c"\\]', function(c) return escapes[c] or ("\\u%04x"):format(c:byte()) end) .. '"'
end

local function isArray(t)
	local n = #t
	if n == 0 then return next(t) == nil end
	for k in pairs(t) do
		if type(k) ~= "number" or k < 1 or k > n or k % 1 ~= 0 then return false end
	end
	return true
end

-- Turns any Lua value into something JSON can hold. Tables are walked to
-- maxDepth; cycles, userdata (Box2D bodies, images) and functions become
-- short descriptive strings, so a dump of a live entity never fails.
local function plain(v, depth, maxDepth, seen, maxItems)
	local t = type(v)
	if t == "nil" or t == "boolean" or t == "string" then return v end
	if t == "number" then
		if v ~= v or v == math.huge or v == -math.huge then return tostring(v) end
		return v
	end
	if t ~= "table" then
		if t == "userdata" and v.typeOf and v.type then
			local ok, name = pcall(v.type, v)
			if ok then
				if name == "Body" and not v:isDestroyed() then
					local x, y = v:getPosition()
					local vx, vy = v:getLinearVelocity()
					return { _type = "Body", x = x, y = y, vx = vx, vy = vy, angle = v:getAngle() }
				end
				return "<" .. tostring(name) .. ">"
			end
		end
		return "<" .. t .. ">"
	end
	if seen[v] then return "<cycle>" end
	if depth >= maxDepth then
		local n = 0
		for _ in pairs(v) do n = n + 1 end
		return ("<table %d keys>"):format(n)
	end
	seen[v] = true
	local out, n = {}, 0
	if isArray(v) then
		for i = 1, #v do
			n = n + 1
			if n > maxItems then out[#out + 1] = ("<%d more>"):format(#v - maxItems); break end
			out[i] = plain(v[i], depth + 1, maxDepth, seen, maxItems)
		end
		out = setmetatable(out, { __array = true })
	else
		for k, val in pairs(v) do
			n = n + 1
			if n > maxItems then out["<more>"] = "truncated at " .. maxItems .. " keys"; break end
			out[tostring(k)] = plain(val, depth + 1, maxDepth, seen, maxItems)
		end
	end
	seen[v] = nil
	return out
end

local function encode(v)
	local t = type(v)
	if t == "nil" then return "null" end
	if t == "boolean" then return tostring(v) end
	if t == "number" then return ("%.14g"):format(v) end
	if t == "string" then return encodeString(v) end
	-- anything a command forgot to pass through plain() still encodes
	if t ~= "table" then return encodeString("<" .. t .. ">") end
	local mt = getmetatable(v)
	if (mt and mt.__array) or isArray(v) then
		local parts = {}
		for i = 1, #v do parts[i] = encode(v[i]) end
		return "[" .. table.concat(parts, ",") .. "]"
	end
	local keys = {}
	for k in pairs(v) do keys[#keys + 1] = k end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	local parts = {}
	for i, k in ipairs(keys) do parts[i] = encodeString(tostring(k)) .. ":" .. encode(v[k]) end
	return "{" .. table.concat(parts, ",") .. "}"
end

local function decode(s)
	local i = 1
	local function ws() i = s:find("[^ \t\r\n]", i) or #s + 1 end
	local value
	local function str()
		i = i + 1
		local buf = {}
		while true do
			local c = s:sub(i, i)
			if c == "" then error("unterminated string") end
			if c == '"' then i = i + 1; break end
			if c == "\\" then
				local e = s:sub(i + 1, i + 1)
				local map = { b = "\b", f = "\f", n = "\n", r = "\r", t = "\t", ['"'] = '"', ["\\"] = "\\", ["/"] = "/" }
				if e == "u" then
					local code = tonumber(s:sub(i + 2, i + 5), 16)
					buf[#buf + 1] = code < 128 and string.char(code) or require("utf8").char(code)
					i = i + 6
				else
					buf[#buf + 1] = map[e] or e
					i = i + 2
				end
			else
				buf[#buf + 1] = c
				i = i + 1
			end
		end
		return table.concat(buf)
	end
	function value()
		ws()
		local c = s:sub(i, i)
		if c == "{" then
			i = i + 1
			local t = {}
			ws()
			if s:sub(i, i) == "}" then i = i + 1; return t end
			while true do
				ws()
				local k = str()
				ws()
				assert(s:sub(i, i) == ":", "expected ':'"); i = i + 1
				t[k] = value()
				ws()
				local d = s:sub(i, i); i = i + 1
				if d == "}" then return t end
				assert(d == ",", "expected ',' or '}'")
			end
		elseif c == "[" then
			i = i + 1
			local t = {}
			ws()
			if s:sub(i, i) == "]" then i = i + 1; return t end
			while true do
				t[#t + 1] = value()
				ws()
				local d = s:sub(i, i); i = i + 1
				if d == "]" then return t end
				assert(d == ",", "expected ',' or ']'")
			end
		elseif c == '"' then return str()
		elseif s:sub(i, i + 3) == "true" then i = i + 4; return true
		elseif s:sub(i, i + 4) == "false" then i = i + 5; return false
		elseif s:sub(i, i + 3) == "null" then i = i + 4; return nil
		else
			local num = s:match("^-?%d+%.?%d*[eE]?[-+]?%d*", i)
			assert(num and #num > 0, "bad JSON at " .. i)
			i = i + #num
			return tonumber(num)
		end
	end
	return value()
end

Bridge.encode, Bridge.decode, Bridge.plain = encode, decode, plain

---------------------------------------------------------------------------
-- Commands
---------------------------------------------------------------------------

local function dump(v, req)
	return plain(v, 0, tonumber(req.depth) or 3, {}, tonumber(req.maxItems) or 200)
end

local function pos(e)
	if e.body and not e.body:isDestroyed() then
		local x, y = e.body:getPosition()
		return x, y
	end
	return e.x, e.y
end

-- Environment for eval: globals plus the live game and a few helpers.
local function evalEnv(game)
	local env = setmetatable({
		game = game,
		data = require("src.data"),
		dump = function(v, depth) return plain(v, 0, depth or 3, {}, 200) end,
		print = function(...) end,   -- replaced per call so output is captured
	}, { __index = _G })
	return env
end

Bridge.commands = {}
local C = Bridge.commands

-- ping: is the game there, and how far along is it
function C.ping(game)
	return { pong = true, time = game and game.time, paused = Bridge.paused, fps = love.timer.getFPS() }
end

-- status: a one-glance summary of where the player is and what's around
function C.status(game)
	local p = game.player
	local px, py
	if p then px, py = pos(p) end
	local kinds = {}
	for _, e in ipairs(game.entities or {}) do
		local k = e.kind or e.type or "?"
		kinds[k] = (kinds[k] or 0) + 1
	end
	return plain({
		time = game.time, field = game.fieldId, state = game.state, paused = Bridge.paused,
		timeScale = require("src.tuning").timeScale,
		player = p and { x = px, y = py, hull = p.hullId or game.playerHull, dead = p.dead, hp = p.hp, credits = game.credits or (game.universe and game.universe.credits) } or nil,
		docked = game.dockedAt and (game.dockedAt.key or game.dockedAt.id) or nil,
		entityKinds = kinds, entities = #(game.entities or {}),
		fps = love.timer.getFPS(),
	}, 0, 3, {}, 200)
end

-- eval: run Lua with `game` in scope. `return x` sends x back (dumped to
-- `depth`); print() output is returned too.
function C.eval(game, req)
	local code = assert(req.code, "eval needs code")
	local env = evalEnv(game)
	local out = {}
	env.print = function(...)
		local parts = {}
		for i = 1, select("#", ...) do parts[i] = tostring((select(i, ...))) end
		out[#out + 1] = table.concat(parts, "\t")
	end
	local fn, err = load("return " .. code, "=bridge", "t", env)
	if not fn then fn, err = load(code, "=bridge", "t", env) end
	if not fn then error(err, 0) end
	local res = { n = 0 }
	local function pack(...) res = { n = select("#", ...), ... } end
	pack(fn())
	local values = {}
	for i = 1, res.n do values[i] = dump(res[i], req) end
	local result = { output = out }
	if res.n == 1 then result.value = values[1] elseif res.n > 1 then result.values = setmetatable(values, { __array = true }) end
	return result
end

-- entities: live bodies in the current map, nearest the player first.
-- Filters: kind, near {x,y}, radius, limit.
function C.entities(game, req)
	local p = game.player
	local cx, cy = req.x, req.y
	if not cx and p then cx, cy = pos(p) end
	cx, cy = cx or 0, cy or 0
	local list = {}
	for _, e in ipairs(game.entities or {}) do
		local k = e.kind or e.type
		if not req.kind or k == req.kind then
			local x, y = pos(e)
			local d = x and math.sqrt((x - cx) ^ 2 + (y - cy) ^ 2) or math.huge
			if not req.radius or d <= req.radius then
				list[#list + 1] = { id = e.id, kind = k, name = e.name, x = x, y = y, dist = d, npc = e.alifeId, hull = e.hullId, dead = e.dead }
			end
		end
	end
	table.sort(list, function(a, b) return a.dist < b.dist end)
	local limit = tonumber(req.limit) or 50
	for i = #list, limit + 1, -1 do list[i] = nil end
	return setmetatable(list, { __array = true })
end

-- npcs: A-Life records (the saved truth, not bodies), with what is driving
-- each one (src/alife_trace.lua). Filters: npc (one id), faction, state,
-- location (substring of the area or lane), limit.
function C.npcs(game, req)
	local records = game.universe and game.universe.npcs or {}
	if req.npc then return dump(records[req.npc], req) end
	local list = {}
	local Tr = require("src.alife_trace")
	local online = {}
	for _, e in ipairs(game.entities or {}) do if e.alifeId then online[e.alifeId] = e end end
	for id, r in pairs(records) do
		local where = tostring(r.area or (r.transit and ("transit:" .. tostring(r.transit.kind) .. "->" .. tostring(r.transit.to))) or r.node or "")
		if (not req.faction or r.faction == req.faction) and (not req.state or r.state == req.state) and (not req.location or where:find(req.location, 1, true)) then
			local e = online[id]
			local okC, ctl = pcall(Tr.controller, game, r, e)
			list[#list + 1] = { id = id, label = r.label, faction = r.faction, ship = r.ship, state = r.state, area = where, node = r.node,
				controller = okC and ctl or nil, online = e ~= nil, entity = e and e.id }
		end
	end
	table.sort(list, function(a, b) return tostring(a.id) < tostring(b.id) end)
	local limit = tonumber(req.limit) or 100
	local total = #list
	for i = #list, limit + 1, -1 do list[i] = nil end
	return { total = total, npcs = setmetatable(list, { __array = true }) }
end

-- pause / resume / step: freeze the simulation and advance it a fixed number
-- of 120 Hz steps, so a check can look at exactly the same moment twice.
function C.pause() Bridge.paused = true; return { paused = true } end
function C.resume() Bridge.paused = false; Bridge.pendingSteps = 0; return { paused = false } end
function C.step(game, req)
	Bridge.paused = true
	local n = math.max(1, math.min(tonumber(req.steps) or 1, 120 * 600))
	Bridge.runSteps(game, n)
	return { stepped = n, time = game.time }
end

-- screenshot: PNG of the next drawn frame, base64. Replies a frame late.
function C.screenshot(game, req, client, id)
	love.graphics.captureScreenshot(function(img)
		local maxW = tonumber(req.maxWidth) or 1280
		local w, h = img:getDimensions()
		local png
		if w > maxW then
			-- scale down on the CPU so a big window doesn't send megabytes
			local s = maxW / w
			local nw, nh = math.floor(w * s), math.floor(h * s)
			local small = love.image.newImageData(nw, nh)
			small:mapPixel(function(x, y) return img:getPixel(math.min(w - 1, math.floor(x / s)), math.min(h - 1, math.floor(y / s))) end)
			png = small:encode("png")
		else
			png = img:encode("png")
		end
		local b64 = love.data.encode("string", "base64", png:getString())
		Bridge.reply(client, id, true, { width = w, height = h, png = b64 })
	end)
	return Bridge.LATER
end

-- key: press and release a key as if the player did (love.keypressed).
function C.key(game, req)
	local k = assert(req.key, "key needs key")
	if love.keypressed then love.keypressed(k, k, false) end
	if love.keyreleased then love.keyreleased(k, k) end
	return { pressed = k }
end

Bridge.LATER = {}

---------------------------------------------------------------------------
-- Server
---------------------------------------------------------------------------

function Bridge.start(port)
	local ok, s = pcall(require, "socket")
	if not ok then print("bridge: LuaSocket not available: " .. tostring(s)); return false end
	socket = s
	Bridge.port = port or Bridge.port
	local srv, err = socket.bind("127.0.0.1", Bridge.port)
	if not srv then print("bridge: could not listen on port " .. Bridge.port .. ": " .. tostring(err)); return false end
	srv:settimeout(0)
	server = srv
	Bridge.active = true
	print("bridge: listening on 127.0.0.1:" .. Bridge.port)
	return true
end

function Bridge.reply(client, id, ok, payload)
	local msg = { id = id, ok = ok }
	if ok then msg.result = payload else msg.error = tostring(payload) end
	local okEnc, line = pcall(encode, msg)
	if not okEnc then line = encode({ id = id, ok = false, error = "could not encode reply: " .. tostring(line) }) end
	line = line .. "\n"
	-- the client may be slow to read a big screenshot; push it all out
	client.sock:settimeout(2)
	local sent, err, last = client.sock:send(line)
	client.sock:settimeout(0)
	if not sent then print("bridge: send failed: " .. tostring(err)) end
end

local function handle(game, client, line)
	local ok, req = pcall(decode, line)
	if not ok or type(req) ~= "table" then return Bridge.reply(client, nil, false, "bad request: " .. tostring(req)) end
	local cmd = C[req.cmd]
	if not cmd then return Bridge.reply(client, req.id, false, "unknown cmd " .. tostring(req.cmd)) end
	if not game and req.cmd ~= "ping" then return Bridge.reply(client, req.id, false, "game not loaded yet") end
	local res = { xpcall(cmd, debug.traceback, game, req, client, req.id) }
	if res[2] == Bridge.LATER then return end
	Bridge.reply(client, req.id, res[1], res[2])
end

-- Called once per frame from love.update.
function Bridge.update(game)
	if not server then return end
	while true do
		local c = server:accept()
		if not c then break end
		c:settimeout(0)
		clients[#clients + 1] = { sock = c, buf = "" }
	end
	for i = #clients, 1, -1 do
		local cl = clients[i]
		local data, err, partial = cl.sock:receive("*a")
		local chunk = data or partial
		if chunk and #chunk > 0 then cl.buf = cl.buf .. chunk end
		while true do
			local nl = cl.buf:find("\n", 1, true)
			if not nl then break end
			local line = cl.buf:sub(1, nl - 1)
			cl.buf = cl.buf:sub(nl + 1)
			if line:match("%S") then handle(game, cl, line) end
		end
		if err == "closed" then cl.sock:close(); table.remove(clients, i) end
	end
end

-- Set by main.lua: advances the sim n fixed steps with the last input.
function Bridge.runSteps(game, n) error("bridge stepping not wired up") end

return Bridge
