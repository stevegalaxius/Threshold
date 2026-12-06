--[[
	The hotbar: keys 1 to 0 along the bottom of the screen, each bound to a
	usable item or an activatable module (src/item_use.lua). Press the key
	to use it, the same as Use in the cargo screen's menu.

	  binding    the bar shows along the bottom of the cargo screen too: drag
	             an item from your hold, or a fitted module (in flight the
	             module stays fitted), onto a slot. Or hover one and press a
	             number; the same number again clears it. Right-click a slot
	             to clear it. A thing sits on one key at a time.
	  saved      per ship (e.hotbar, carried by Ship.record), so a ship you
	             swap into keeps its own bar.
	  default    a ship with no bar yet gets one: patch kits on 1 if it
	             carries any (what Q does), then each fitted module that
	             can be activated.

	Slots show the item's icon, uses left (hold count, or the module's
	feed), a cooldown sweep and the cast in progress. A slot whose thing
	can't be used right now is dimmed; the reason shows on press.
]]
local ItemUse = require("src.item_use")
local HUD = require("src.hud")

local Hotbar = { SLOTS = 10 }

local KEYS = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "0" }
local SLOT_OF = {}
for i, k in ipairs(KEYS) do SLOT_OF[k] = i; SLOT_OF["kp" .. k] = i end

-- Which slot a key press is, if any.
function Hotbar.slotFor(key) return SLOT_OF[key] end
function Hotbar.keyLabel(i) return KEYS[i] end

-- The ship's bar, made the first time it's asked for.
function Hotbar.of(e)
	if not e then return nil end
	if not e.hotbar then
		local bar = {}
		local n = 0
		if ItemUse.charges(e, "patch_kit") > 0 then n = 1; bar[1] = "patch_kit" end
		for _, id in pairs(e.loadout or {}) do
			if id and ItemUse.isModule(id) and ItemUse.usable(id) then
				local dup = false
				for _, b in pairs(bar) do if b == id then dup = true end end
				if not dup and n < Hotbar.SLOTS then n = n + 1; bar[n] = id end
			end
		end
		e.hotbar = bar
	end
	return e.hotbar
end

-- Put id on slot i (taking it off any other); the same id again clears i,
-- unless keep (a drag onto the slot only ever sets it).
function Hotbar.bind(e, i, id, keep)
	local bar = Hotbar.of(e)
	if not bar or not i then return false end
	if bar[i] == id then
		if keep then return true, id end
		bar[i] = nil; return true, nil
	end
	for k, b in pairs(bar) do if b == id then bar[k] = nil end end
	bar[i] = id
	return true, id
end

-- Press key i: use what's bound there.
function Hotbar.activate(game, i)
	local e = game.player
	if not e or e.dead then return false end
	local id = Hotbar.of(e)[i]
	if not id then return false end
	local ok, why = ItemUse.begin(game, e, id)
	if not ok and why then game:toast(why, 1.5) end
	return ok
end

-- Drawing ----------------------------------------------------------------------

local SIZE, GAP = 46, 6

function Hotbar.rect(i)
	local w, h = love.graphics.getDimensions()
	local total = Hotbar.SLOTS * SIZE + (Hotbar.SLOTS - 1) * GAP
	local x = (w - total) / 2 + (i - 1) * (SIZE + GAP)
	return { x = x, y = h - SIZE - 14, w = SIZE, h = SIZE }
end
function Hotbar.top() return love.graphics.getHeight() - SIZE - 14 end
-- Room a screen leaves at the bottom so the bar stays visible over it.
Hotbar.RESERVE = SIZE + 24
function Hotbar.slotAt(mx, my)
	for i = 1, Hotbar.SLOTS do
		if require("src.ui.kit").inside(Hotbar.rect(i), mx, my) then return i end
	end
end
-- Clear a slot (right-click on it in the cargo screen).
function Hotbar.clear(e, i) local bar = Hotbar.of(e); if bar then bar[i] = nil end end

function Hotbar.draw(game)
	local e = game.player
	if not e or e.dead then return end
	local lg = love.graphics
	local bar = Hotbar.of(e)
	local Icons = require("src.icons")
	for i = 1, Hotbar.SLOTS do
		local r = Hotbar.rect(i)
		local id = bar[i]
		HUD.panel(r.x, r.y, r.w, r.h)
		if id then
			local ok = ItemUse.can(game, e, id)
			local charges = ItemUse.charges(e, id)
			-- (modules have no icon art yet: their name stands in)
			local okDraw, drew = pcall(Icons.drawInRect, id, r.x + 4, r.y + 4, r.w - 8, r.h - 8, nil, ok and 1 or 0.35, 4)
			if not (okDraw and drew) then
				lg.setFont(HUD.font(10)); lg.setColor(HUD.INK[1], HUD.INK[2], HUD.INK[3], ok and 1 or 0.4)
				lg.printf(ItemUse.name(id), r.x + 2, r.y + 13, r.w - 4, "center")
			end
			-- cooldown: a shade that shrinks from the top as it comes ready
			local cfg = ItemUse.def(id)
			local cd = ItemUse.cooldown(game, e, id)
			if cd > 0 and cfg and (cfg.cooldown or 0) > 0 then
				local f = math.min(1, cd / cfg.cooldown)
				lg.setColor(0, 0, 0, 0.55)
				lg.rectangle("fill", r.x + 2, r.y + 2 + (r.h - 4) * (1 - f), r.w - 4, (r.h - 4) * f)
				lg.setFont(HUD.font(12)); lg.setColor(HUD.INK)
				lg.printf(tostring(math.ceil(cd)), r.x, r.y + r.h / 2 - 7, r.w, "center")
			end
			-- the cast in progress: a bar along the bottom
			if e.casting and e.casting.id == id then
				lg.setColor(HUD.AQUA)
				lg.rectangle("fill", r.x + 3, r.y + r.h - 6, (r.w - 6) * math.min(1, e.casting.t / e.casting.time), 3)
			end
			if charges ~= math.huge then
				lg.setFont(HUD.font(11)); lg.setColor(charges > 0 and HUD.INK or HUD.WARN)
				lg.printf(tostring(charges), r.x, r.y + r.h - 16, r.w - 4, "right")
			end
		end
		lg.setFont(HUD.font(11)); lg.setColor(HUD.DIM)
		lg.print(KEYS[i], r.x + 4, r.y + 2)
	end
end

return Hotbar
