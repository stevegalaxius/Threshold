--[[
	A stack of button lists, shared by the main menu and the pause menu.
	Each page is a function returning { title =, items = { { label =,
	detail =, run =, enabled = } } }, rebuilt every frame so labels (save
	times, setting values) are always current. An item's run may return a
	page to open on top; Esc or Backspace goes back one page.

	  local m = List.new(rootPage)
	  m:draw(x, y, w)  m:keypressed(key)  m:mousepressed(x, y, w, mx, my)

	Also the pages both menus use: List.slots (pick a save slot) and
	List.settings.
]]
local HUD = require("src.hud")
local Save = require("src.save")
local Settings = require("src.settings")
local inside = require("src.ui.kit").inside

local List = {}
List.__index = List

local ROW, GAP = 44, 10

function List.new(root)
	return setmetatable({ stack = { root }, sel = 1 }, List)
end

function List:page() return self.stack[#self.stack]() end
function List:depth() return #self.stack end

function List:push(page) self.stack[#self.stack + 1] = page; self.sel = 1 end

-- false when already at the root page (the caller decides what Esc does there)
function List:back()
	if #self.stack == 1 then return false end
	self.stack[#self.stack] = nil
	self.sel = 1
	return true
end

function List:height() return #self:page().items * (ROW + GAP) end

local function rows(items, x, y, w)
	local r = {}
	for i = 1, #items do r[i] = { x = x, y = y + (i - 1) * (ROW + GAP), w = w, h = ROW } end
	return r
end

local function activate(self, item)
	if not item or item.enabled == false then return end
	require("src.sound").ui("ui_click")
	local nextPage = item.run and item.run()
	if type(nextPage) == "function" then self:push(nextPage) end
end

function List:draw(x, y, w)
	local lg = love.graphics
	local page = self:page()
	if self.sel > #page.items then self.sel = #page.items end
	local mx, my = love.mouse.getPosition()
	if page.title then
		lg.setFont(HUD.font(16)); lg.setColor(HUD.AQUA)
		lg.printf(page.title, x, y - 34, w, "center")
	end
	for i, r in ipairs(rows(page.items, x, y, w)) do
		local it = page.items[i]
		if inside(r, mx, my) and love.mouse.isVisible() then self.sel = i end
		local on = i == self.sel and it.enabled ~= false
		lg.setColor(HUD.AQUA[1], HUD.AQUA[2], HUD.AQUA[3], on and .32 or .12)
		lg.rectangle("fill", r.x, r.y, r.w, r.h, 6, 6)
		lg.setColor(it.enabled == false and HUD.DIM or HUD.INK)
		lg.setFont(HUD.font(15))
		if it.detail then
			lg.printf(it.label, r.x + 16, r.y + 14, r.w - 32, "left")
			lg.setColor(HUD.DIM)
			lg.printf(it.detail, r.x + 16, r.y + 14, r.w - 32, "right")
		else
			lg.printf(it.label, r.x, r.y + 14, r.w, "center")
		end
	end
	if page.note then
		lg.setFont(HUD.font(11)); lg.setColor(HUD.DIM)
		lg.printf(page.note, x, y + #page.items * (ROW + GAP) + 4, w, "center")
	end
	lg.setColor(1, 1, 1)
end

function List:keypressed(key)
	local items = self:page().items
	local n = #items
	if key == "up" or key == "w" then
		for _ = 1, n do self.sel = (self.sel - 2) % n + 1; if items[self.sel].enabled ~= false then break end end
	elseif key == "down" or key == "s" or key == "tab" then
		for _ = 1, n do self.sel = self.sel % n + 1; if items[self.sel].enabled ~= false then break end end
	elseif key == "return" or key == "kpenter" or key == "space" then
		activate(self, items[self.sel])
	elseif key == "escape" or key == "backspace" then
		return self:back()
	elseif tonumber(key) and items[tonumber(key)] then
		self.sel = tonumber(key)
		activate(self, items[self.sel])
	else
		return false
	end
	return true
end

function List:mousepressed(x, y, w, mx, my)
	local items = self:page().items
	for i, r in ipairs(rows(items, x, y, w)) do
		if inside(r, mx, my) then self.sel = i; activate(self, items[i]); return true end
	end
	return false
end

local function when(t)
	if not t then return "empty" end
	return os.date("%d %b  %H:%M", t)
end

-- The save slots as a page. writing: only the slots the player writes to
-- (quick and the three numbered ones), and empty ones are pickable too.
function List.slots(title, writing, pick, note)
	return function()
		local items = {}
		for _, s in ipairs(Save.SLOTS) do
			if not (writing and s.id == "auto") then
				local t = Save.modtime(s.id)
				items[#items + 1] = { label = s.label, detail = when(t), enabled = writing or t ~= nil,
					run = function() return pick(s.id) end }
			end
		end
		return { title = title, items = items, note = note and note() }
	end
end

function List.settings()
	local items = {}
	local silent = require("src.sound").problem
	for _, s in ipairs(Settings.LIST) do
		local on = Settings.get(s.key)
		if s.steps then
			-- a level: each press goes to the next one round
			local at = 1
			for i, v in ipairs(s.steps) do if v == on then at = i end end
			items[#items + 1] = { label = s.label, detail = on == 0 and "Off" or on .. "%" .. (silent and s.key == "sound" and ", not working" or ""),
				run = function() Settings.set(s.key, s.steps[at % #s.steps + 1]) end }
		else
			items[#items + 1] = { label = s.label, detail = on and "On" or "Off",
				run = function() Settings.set(s.key, not Settings.get(s.key)) end }
		end
	end
	return { title = "SETTINGS", items = items, note = silent and "No sound: " .. silent:match("[^\n]*"):sub(1, 90) or "Esc to go back" }
end

return List
