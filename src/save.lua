--[[
	Save files. A save is one plain Lua table (see Game:saveState in
	src/world.lua for what's in it) written out as a Lua literal:

	  return { version = 1, field = "planet", ... }

	It's read back in an empty sandbox, so a save file can only hold data,
	never run code. A save from another VERSION is refused (Save.upgrade).

	Files live in LÖVE's save folder (love.filesystem.getSaveDirectory()),
	one per slot: save_<slot>.lua.
]]

local Save = { VERSION = 5 }

local function isIdent(k)
	return type(k) == "string" and k:match("^[%a_][%w_]*$") ~= nil
end

-- A value as Lua source. Tables with keys 1..n are written as lists, the
-- rest with sorted keys so the same state always writes the same file.
local function encode(v, indent, out)
	local t = type(v)
	if t == "number" then
		if v ~= v or v == math.huge or v == -math.huge then out[#out + 1] = "0"
		elseif v % 1 == 0 and math.abs(v) < 2 ^ 53 then out[#out + 1] = string.format("%d", v)
		else
			-- the shortest form that reads back as the same double: most
			-- coordinates need 15 or 16 digits, and %.17g pads every one
			local s = string.format("%.15g", v)
			if tonumber(s) ~= v then
				s = string.format("%.16g", v)
				if tonumber(s) ~= v then s = string.format("%.17g", v) end
			end
			out[#out + 1] = s
		end
	elseif t == "string" then
		out[#out + 1] = string.format("%q", v)
	elseif t == "nil" then
		-- only reachable as a hole in a list (an empty slot): keep its place
		out[#out + 1] = "nil"
	elseif t == "boolean" then
		out[#out + 1] = tostring(v)
	elseif t == "table" then
		local n = #v
		local keys = {}
		for k in pairs(v) do
			if not (type(k) == "number" and k >= 1 and k <= n and k % 1 == 0) then table.insert(keys, k) end
		end
		table.sort(keys, function(a, b)
			if type(a) == type(b) then return a < b end
			return type(a) == "number"
		end)
		if n == 0 and #keys == 0 then out[#out + 1] = "{}" return end
		-- A list of plain values (path points, ids) goes on one line, with
		-- any plain keyed fields after it: a line per number made most of
		-- a save's size.
		if n > 0 then
			local flat = true
			for i = 1, n do
				local ti = type(v[i])
				if ti == "table" or ti == "nil" then flat = false break end
			end
			for _, k in ipairs(keys) do
				if not flat then break end
				if type(v[k]) == "table" or not isIdent(k) then flat = false end
			end
			if flat then
				out[#out + 1] = "{"
				for i = 1, n do
					if i > 1 then out[#out + 1] = ", " end
					encode(v[i], indent, out)
				end
				for _, k in ipairs(keys) do
					out[#out + 1] = ", " .. k .. " = "
					encode(v[k], indent, out)
				end
				out[#out + 1] = "}"
				return
			end
		end
		local pad = indent .. "\t"
		out[#out + 1] = "{\n"
		for i = 1, n do
			out[#out + 1] = pad
			encode(v[i], pad, out)
			out[#out + 1] = ",\n"
		end
		for _, k in ipairs(keys) do
			out[#out + 1] = pad
			if isIdent(k) then
				out[#out + 1] = k
			else
				out[#out + 1] = "["
				encode(k, pad, out)
				out[#out + 1] = "]"
			end
			out[#out + 1] = " = "
			encode(v[k], pad, out)
			out[#out + 1] = ",\n"
		end
		out[#out + 1] = indent .. "}"
	else
		error("can't save a " .. t, 0)
	end
end

function Save.encode(v)
	local out = {}
	encode(v, "", out)
	return table.concat(out)
end

function Save.decode(src)
	if not src:match("^%s*return") then src = "return " .. src end
	local chunk, err = loadstring(src, "=save")
	if not chunk then return nil, err end
	setfenv(chunk, {})
	local ok, v = pcall(chunk)
	if not ok then return nil, v end
	if type(v) ~= "table" then return nil, "not a save file" end
	return v
end

-- Saves from an older build don't load: while the game is pre-alpha there
-- are no upgrade steps, so bump VERSION whenever the save format changes.
function Save.upgrade(state)
	local v = state.version or 0
	if v > Save.VERSION then return nil, "made by a newer version of the game" end
	if v < Save.VERSION then return nil, "made by an older build of the game: start a new game" end
	return state
end

local function fileName(slot) return ("save_%s.lua"):format(slot or "quick") end

-- Saves are written gzip-compressed: the text is mostly numbers and
-- squeezes about 8 times. Save.PLAIN (love . --plainsave) writes the
-- readable Lua instead, for debugging; reading takes either, told apart by
-- gzip's first two bytes.
Save.PLAIN = false

function Save.pack(text)
	if Save.PLAIN then return text end
	return love.data.compress("string", "gzip", text, 6)
end

function Save.unpack(data)
	if data:byte(1) == 0x1f and data:byte(2) == 0x8b then
		return love.data.decompress("string", "gzip", data)
	end
	return data
end

function Save.write(slot, state)
	state.version = Save.VERSION
	local ok, err = love.filesystem.write(fileName(slot), Save.pack("return " .. Save.encode(state) .. "\n"))
	return ok, err
end

function Save.read(slot)
	local src = love.filesystem.read(fileName(slot))
	if not src then return nil, "no save in slot " .. tostring(slot or "quick") end
	local okz, text = pcall(Save.unpack, src)
	if not okz then return nil, "damaged save file" end
	local state, err = Save.decode(text)
	if not state then return nil, err end
	return Save.upgrade(state)
end

function Save.delete(slot)
	love.filesystem.remove(fileName(slot))
end

function Save.exists(slot)
	return love.filesystem.getInfo(fileName(slot)) ~= nil
end

-- The player's saves: the autosave (docking, quitting), F5's quick save and
-- three slots written from the pause menu. The main menu lists these.
Save.SLOTS = {
	{ id = "auto", label = "Autosave" },
	{ id = "quick", label = "Quick save" },
	{ id = "slot1", label = "Slot 1" },
	{ id = "slot2", label = "Slot 2" },
	{ id = "slot3", label = "Slot 3" },
}

-- When a slot was last written (os.time seconds), or nil when it's empty.
function Save.modtime(slot)
	local info = love.filesystem.getInfo(fileName(slot))
	return info and (info.modtime or 0) or nil
end

-- The most recently written of the player's saves, or nil if there are none.
function Save.newest()
	local best, bestT
	for _, s in ipairs(Save.SLOTS) do
		local slot = s.id
		local info = love.filesystem.getInfo(fileName(slot))
		if info and (not bestT or (info.modtime or 0) > bestT) then best, bestT = slot, info.modtime or 0 end
	end
	return best
end

return Save
