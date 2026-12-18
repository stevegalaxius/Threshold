-- Writes docs/stations.md: every station with its location, faction,
-- services and facilities, generated from src/world_layout.lua.
-- Run from the repo root:
--   luajit tools/station_doc.lua          rewrite the doc
--   luajit tools/station_doc.lua --check  exit 1 if the doc is out of date
-- The Notes column is hand-written: the script keeps whatever is there,
-- matched by station id.
package.path = "./?.lua;" .. package.path
local W = require("src.world_layout")
local Rep = require("src.reputation")
local Slots = require("src.station_slots")
local PATH = "docs/stations.md"

local function read(path)
	local f = io.open(path, "r")
	if not f then return nil end
	local s = f:read("*a")
	f:close()
	return s
end

-- Area names and moon parents come from src/fields.lua's source text, because
-- that module needs LÖVE to load.
local fieldsSrc = assert(read("src/fields.lua"), "run from the repo root")
local names, parent = {}, {}
for id, name in fieldsSrc:gmatch('\nFields%.([%w_]+) = [%w_]*%(?{%s*name = "([^"]+)"') do names[id] = name end
for id, block in fieldsSrc:gmatch('\nFields%.([%w_]+) = {(.-)\n}') do names[id] = names[id] or block:match('name = "([^"]+)"') end
for id, p in fieldsSrc:gmatch('\n\t([%w_]+) = { parent = "([%w_]+)"') do parent[id] = p end
-- outposts (Fields.outposts) are out in their planet's space, not on a moon
local outpost = {}
for id, p, name in fieldsSrc:gmatch('\n\t([%w_]+) = { parent = "([%w_]+)", name = "([^"]+)"') do outpost[id], names[id] = true, name end
local order = {}
for i, id in ipairs(assert(load("return " .. fieldsSrc:match("Fields%.list = (%b{})")))()) do order[id] = i end

local function title(id) return (id:gsub("_", " "):gsub("^%l", string.upper)) end
local function areaName(id) return names[id] or title(id) end
local function location(area)
	local p = parent[area]
	if p and outpost[area] then return areaName(area) .. ", " .. areaName(p) .. " space" end
	if p then return areaName(area) .. ", " .. areaName(p) end
	return areaName(area)
end
local function root(area) return parent[area] and root(parent[area]) or area end

-- Hand-written notes from the current doc, by station id.
local notes = {}
for line in (read(PATH) or ""):gmatch("[^\n]+") do
	local id, note = line:match("^| .- | `(station:[%w_]+)` |.*| ([^|]*) |$")
	if id then notes[id] = note:match("^%s*(.-)%s*$") end
end

local function list(t)
	local out = {}
	for k in pairs(t or {}) do
		-- use_* entries are consumption, not production
		if not tostring(k):match("^use_") then out[#out + 1] = tostring(k):gsub("_", " ") end
	end
	table.sort(out)
	return table.concat(out, ", ")
end
local function cell(s) return (tostring(s or ""):gsub("|", "/")) end

local areas = {}
for area in pairs(W.stations) do areas[#areas + 1] = area end
table.sort(areas, function(a, b)
	local ra, rb = order[root(a)] or 999, order[root(b)] or 999
	if ra ~= rb then return ra < rb end
	if (parent[a] ~= nil) ~= (parent[b] ~= nil) then return parent[a] == nil end
	if (order[a] or 999) ~= (order[b] or 999) then return (order[a] or 999) < (order[b] or 999) end
	return a < b
end)

local total, index, body = 0, {}, {}
local lastRoot
-- Specials (the Heaven-Ladder) live outside W.stations but are real stations.
local specials = {}
for _, sp in pairs(W.specials or {}) do
	specials[sp.area] = specials[sp.area] or {}
	table.insert(specials[sp.area], sp)
end
for _, area in ipairs(areas) do
	local stations = {}
	for _, s in ipairs(W.stations[area]) do stations[#stations + 1] = s end
	for _, s in ipairs(specials[area] or {}) do stations[#stations + 1] = s end
	if #stations > 0 then
		if root(area) ~= lastRoot then
			lastRoot = root(area)
			body[#body + 1] = ""
			body[#body + 1] = "## " .. areaName(lastRoot)
		end
		body[#body + 1] = ""
		body[#body + 1] = "### " .. location(area)
		body[#body + 1] = ""
		body[#body + 1] = "| Station | Id | Faction | Role | Services | Facilities | Slots | Layout | Notes |"
		body[#body + 1] = "|---|---|---|---|---|---|---|---|---|"
		local here = {}
		for _, s in ipairs(stations) do
			total = total + 1
			local f = Rep.NODES[s.id]
			if f == nil then f = Rep.AREAS[area] end
			local faction = f and Rep.FACTIONS[f] and Rep.FACTIONS[f].name or (f == false and "independent" or "")
			local extra = {}
			if s.hub then extra[#extra + 1] = "logistics hub" end
			if s.residential then extra[#extra + 1] = ("homes for %d"):format(s.residential.population or 0) end
			local fac = list(s.facilities)
			if #extra > 0 then fac = table.concat(extra, ", ") .. (fac ~= "" and "; " .. fac or "") end
			local name = s.name or s.id
			here[#here + 1] = name
			local role = s.role and (s.role .. (s.size and ", " .. s.size or "")) or (s.size or "")
			body[#body + 1] = ("| %s | `%s` | %s | %s | %s | %s | %s | %s | %s |"):format(cell(name), s.id, cell(faction), cell(role),
				cell(table.concat(s.services or {}, ", ")), cell(fac), cell(Slots.describe(s, area)), cell(s.layout or ""), cell(notes[s.id]))
		end
		index[#index + 1] = ("- **%s**: %s"):format(location(area), table.concat(here, ", "))
	end
end

local out = {
	"# Station registry",
	"",
	"Generated by `tools/station_doc.lua` from `src/world_layout.lua` (factions from `src/reputation.lua`).",
	"Do not edit by hand except the Notes column, which the script keeps. After changing stations, run",
	"`luajit tools/station_doc.lua`. `love . --test` fails when this file is out of date.",
	"",
	"When naming a station anywhere, give its location too, as in the index below: \"Saturn Logistics (Saturn)\".",
	"",
	("%d stations."):format(total),
	"",
	"## Index",
	"",
}
for _, l in ipairs(index) do out[#out + 1] = l end
for _, l in ipairs(body) do out[#out + 1] = l end
local text = table.concat(out, "\n") .. "\n"

local M = {}
function M.text() return text end
function M.current() return read(PATH) == text end

if not ... or arg and arg[0] and arg[0]:match("station_doc") then
	if arg and arg[1] == "--check" then
		if M.current() then print(PATH .. " is up to date") os.exit(0) end
		print(PATH .. " is out of date: run luajit tools/station_doc.lua") os.exit(1)
	end
	local f = assert(io.open(PATH, "w"))
	f:write(text)
	f:close()
	print(("wrote %s (%d stations)"):format(PATH, total))
end
return M
