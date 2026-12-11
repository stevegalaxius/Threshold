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
		else out[#out + 1] = string.format("%.17g", v) end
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

function Save.write(slot, state)
	state.version = Save.VERSION
	local ok, err = love.filesystem.write(fileName(slot), "return " .. Save.encode(state) .. "\n")
	return ok, err
end

function Save.read(slot)
	local src = love.filesystem.read(fileName(slot))
	if not src then return nil, "no save in slot " .. tostring(slot or "quick") end
	local state, err = Save.decode(src)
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
