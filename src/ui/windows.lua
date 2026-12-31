--[[
	The movable windows: frames, order, dragging, resizing and where each
	one was left. This file knows nothing about what a window shows; the
	screens register themselves in src/ui/desk.lua.

	  WM.define(id, def)     def = {
	    title                string, or function(game)
	    w, h, minW, minH     the size it opens at, and the least it takes
	                         (h may be a function of the screen's height)
	    clear()              room it leaves at the bottom instead of WM.CLEAR
	    half                 true: opens no wider than half the screen, so two
	                         fit side by side for dragging goods across
	    place(sw, sh, w, h)  where it opens the first time (x, y)
	    draw(game, r)        draws into the rect r. May return the height it
	                         needed: more than r.h and the window scrolls.
	    press(game, mx, my, button), wheel(game, dy, dx), key(game, key)
	                         wheel and key return true when they used it
	    offered(game)        may it be open now? (nil: always)
	    shown(game)          for a window that follows something else (a
	                         call, a wreck in reach): open while this is
	                         true. Its onClose must end that something.
	    onClose(game)        the player closed it
	    full()               a big window: returns the rect it fills. It stays
	                         behind the others and can't be moved or pinned.
	    header(game, r)      draws in the title bar, right of the title, after
	                         draw; headerPress(game, mx, my) takes clicks there
	    station              true: closes on undocking, back on the next dock
	    keepFocus            keeps its keys when you click out in the world
	  }

	Rules (docs/player/windows.md):
	  - drag the title bar, resize from a bottom corner; edges snap to the
	    screen's and to other windows'
	  - Esc closes the front window that isn't pinned
	  - the front window gets a key only if it uses it. Clicking out in the
	    world takes the keys away from it until you touch it again.
	  - place, size and pins are kept in the settings file (src/settings.lua),
	    each with the screen it was set on, so a smaller screen moves a
	    window back into view and a bigger one puts it back at its edge.
]]
local HUD = require("src.hud")
local Kit = require("src.ui.kit")
local inside = Kit.inside
local lg = love.graphics
local floor, max, min, abs = math.floor, math.max, math.min, math.abs

local WM = { defs = {}, ids = {}, open = {}, rects = {}, pinned = {}, scroll = {}, focus = nil }
WM.TITLE, WM.PAD, WM.SNAP, WM.GRIP = 28, 10, 10, 16
WM.BIG_TITLE = 36      -- a big window's title bar, with its panes in it
-- Kept clear at the bottom of a small screen by windows you haven't placed
-- yourself: the hotbar and the service bar.
WM.CLEAR = 190

local need = {}        -- id -> height its draw asked for
local held = {}        -- mouse buttons whose press the UI took
local grab             -- the drag or resize under way

function WM.define(id, def)
	if not WM.defs[id] then WM.ids[#WM.ids + 1] = id end
	def.id = id
	WM.defs[id] = def
end

-- Order and state ------------------------------------------------------------

local function indexOf(id)
	for i, o in ipairs(WM.open) do if o == id then return i end end
end
function WM.isOpen(id) return indexOf(id) ~= nil end

function WM.offered(game, id)
	local def = WM.defs[id]
	return def ~= nil and (not def.offered or def.offered(game) and true or false)
end

function WM.raise(id)
	local i = indexOf(id)
	if not i then return end
	table.remove(WM.open, i)
	-- (a big window stays at the back, or it would hide the rest)
	table.insert(WM.open, WM.defs[id].full and 1 or #WM.open + 1, id)
	WM.focus = id
end

function WM.show(game, id)
	if not WM.offered(game, id) then return false end
	if not indexOf(id) then
		WM.open[#WM.open + 1] = id
		WM.scroll[id] = 0
		local def = WM.defs[id]
		if def.onOpen then def.onOpen(game) end
		WM.save()
	end
	WM.raise(id)
	return true
end

-- quiet: it went away by itself, so there's nothing to tell its owner.
function WM.close(game, id, quiet)
	local i = indexOf(id)
	if not i then return false end
	table.remove(WM.open, i)
	if WM.focus == id then WM.focus = nil end
	if grab and grab.id == id then grab = nil end
	local def = WM.defs[id]
	if not quiet and def.onClose then def.onClose(game) end
	WM.save()
	return true
end

function WM.toggle(game, id)
	if WM.isOpen(id) then WM.close(game, id) return false end
	return WM.show(game, id)
end

function WM.closeAll(game)
	for i = #WM.open, 1, -1 do WM.close(game, WM.open[i]) end
end

-- Put windows away for a while without closing them (their owner isn't told),
-- and bring them back, behind whatever has opened since.
function WM.stow(which)
	local away = {}
	for i = #WM.open, 1, -1 do
		if which(WM.open[i], WM.defs[WM.open[i]]) then table.insert(away, 1, table.remove(WM.open, i)) end
	end
	for _, id in ipairs(away) do if WM.focus == id then WM.focus = nil end end
	return away
end
function WM.unstow(away)
	for i = #away, 1, -1 do if not indexOf(away[i]) then table.insert(WM.open, 1, away[i]) end end
end

function WM.front() return WM.open[#WM.open] end

-- Windows that follow something else open and close with it, and one that's
-- no longer offered (you undocked) goes.
function WM.sync(game)
	for _, id in ipairs(WM.ids) do
		local def = WM.defs[id]
		if def.shown then
			local on = def.shown(game) and true or false
			if on and not indexOf(id) then WM.show(game, id)
			elseif not on and indexOf(id) then WM.close(game, id, true) end
		end
	end
	for i = #WM.open, 1, -1 do
		if not WM.offered(game, WM.open[i]) then WM.close(game, WM.open[i], true) end
	end
end

-- Where they are ---------------------------------------------------------------

local function clamp(r)
	local sw, sh = lg.getDimensions()
	r.w, r.h = min(r.w, sw), min(r.h, sh)
	r.x = max(0, min(r.x, sw - r.w))
	r.y = max(0, min(r.y, sh - r.h))
	return r
end

-- The least a window can be on this screen.
local function least(def)
	local sw, sh = lg.getDimensions()
	return min(def.minW or 260, sw), min(def.minH or 140, sh)
end

function WM.rect(id)
	local def = WM.defs[id]
	if def.full then return clamp(def.full()) end
	local sw, sh = lg.getDimensions()
	local r = WM.rects[id]
	if not r then
		local lw, lh = least(def)
		local room = sh - (def.clear and def.clear() or WM.CLEAR)
		local h = type(def.h) == "function" and def.h(sh) or def.h or 360
		local w = min(def.w or 480, sw - 16)
		h = min(h, max(lh, room))
		if def.half then w = min(w, max(lw, floor(sw / 2) - 20)) end
		local x, y
		if def.place then x, y = def.place(sw, sh, w, h) else x, y = (sw - w) / 2, (sh - h) / 2 end
		y = min(y, room - h)
		-- (not remembered until you move it: a new screen size starts fresh)
		return clamp({ x = floor(x), y = floor(y), w = w, h = h })
	end
	-- set on another screen size: keep its distance to the nearer edges
	local x, y = r.x, r.y
	if r.sw ~= sw and r.x + r.w / 2 > r.sw / 2 then x = sw - (r.sw - r.x) end
	if r.sh ~= sh and r.y + r.h / 2 > r.sh / 2 then y = sh - (r.sh - r.y) end
	return clamp({ x = x, y = y, w = r.w, h = r.h })
end

function WM.setRect(id, x, y, w, h)
	local sw, sh = lg.getDimensions()
	local r = clamp({ x = floor(x), y = floor(y), w = floor(w), h = floor(h) })
	r.sw, r.sh = sw, sh
	WM.rects[id] = r
end

-- What's inside the frame.
function WM.content(id)
	local r, title = WM.rect(id), WM.defs[id].full and WM.BIG_TITLE or WM.TITLE
	return { x = r.x + WM.PAD, y = r.y + title + 6, w = r.w - WM.PAD * 2, h = max(0, r.h - title - 6 - WM.PAD) }
end

function WM.reset()
	WM.rects, WM.pinned, WM.scroll = {}, {}, {}
	grab = nil
	WM.save()
end

-- Kept with the player's settings, and only when those are in use (a plain
-- launch): tests and probes leave the file alone.
function WM.save()
	local Settings = require("src.settings")
	if not Settings.loaded then return end
	local rects, pins = {}, {}
	for id, r in pairs(WM.rects) do rects[id] = { x = r.x, y = r.y, w = r.w, h = r.h, sw = r.sw, sh = r.sh } end
	for id, on in pairs(WM.pinned) do if on then pins[id] = WM.isOpen(id) and "open" or "shut" end end
	Settings.store("windows", { rects = rects, pins = pins })
end

-- As left last time. A pinned window that was open comes back open.
function WM.restore(saved)
	WM.rects, WM.pinned, WM.open, WM.focus = {}, {}, {}, nil
	for id, r in pairs(type(saved) == "table" and saved.rects or {}) do
		if WM.defs[id] and tonumber(r.x) and tonumber(r.y) and tonumber(r.w) and tonumber(r.h) and tonumber(r.sw) and tonumber(r.sh) then WM.rects[id] = r end
	end
	for id, how in pairs(type(saved) == "table" and saved.pins or {}) do
		if WM.defs[id] then
			WM.pinned[id] = true
			if how == "open" and not WM.defs[id].shown then WM.open[#WM.open + 1] = id end
		end
	end
	table.sort(WM.open)
end

-- The mouse ----------------------------------------------------------------------

-- The window under a screen point, front first.
function WM.at(mx, my)
	for i = #WM.open, 1, -1 do
		local id = WM.open[i]
		if inside(WM.rect(id), mx, my) then return id end
	end
end

-- Does the pointer belong to the windows? Over one, dragging one, or while
-- a button whose press they took is still down (so letting go of a drag
-- out in the open never fires the guns).
function WM.busy() return grab ~= nil or next(held) ~= nil end
function WM.take(button) held[button] = true end

local function buttons(r, full)
	if full then return { x = r.x + r.w - 30, y = r.y + 8, w = 20, h = 20 } end
	return { x = r.x + r.w - 26, y = r.y + 4, w = 20, h = 20 }, { x = r.x + r.w - 50, y = r.y + 4, w = 20, h = 20 }
end

local function grips(r)
	local g = WM.GRIP
	return { x = r.x + r.w - g, y = r.y + r.h - g, w = g, h = g }, { x = r.x, y = r.y + r.h - g, w = g, h = g }
end

-- Returns true if the press was on a window.
function WM.mousepressed(game, mx, my, button, mods)
	local id = WM.at(mx, my)
	if not id then
		if not (WM.focus and WM.defs[WM.focus].keepFocus) then WM.focus = nil end
		return false
	end
	WM.take(button)
	WM.raise(id)
	local def, r = WM.defs[id], WM.rect(id)
	local close, pin = buttons(r, def.full)
	if button == 1 and inside(close, mx, my) then WM.close(game, id) return true end
	if def.full then
		if button == 1 and my < r.y + WM.BIG_TITLE then def.headerPress(game, mx, my) return true end
	elseif button == 1 then
		if inside(pin, mx, my) then WM.pinned[id] = not WM.pinned[id] or nil; WM.save() return true end
		local right, left = grips(r)
		if inside(right, mx, my) or inside(left, mx, my) then
			grab = { id = id, size = inside(left, mx, my) and "left" or "right", mx = mx, my = my, r = r }
			return true
		end
		if my < r.y + WM.TITLE then
			grab = { id = id, mx = mx, my = my, r = r }
			return true
		end
	end
	local c = WM.content(id)
	if def.press and inside(c, mx, my) then
		WM.view(id, function() def.press(game, mx, my, button, mods) end)
	end
	return true
end

-- Line one edge (or its pair) up with the nearest thing to line up with.
local function snapped(v, size, lines)
	local best, by = WM.SNAP + 1, 0
	for _, l in ipairs(lines) do
		for _, e in ipairs({ v, size and v + size or nil }) do
			if abs(l - e) < best then best, by = abs(l - e), l - e end
		end
	end
	return v + by
end

local function snapLines(id, r)
	local sw, sh = lg.getDimensions()
	local xs, ys = { 0, sw }, { 0, sh }
	for _, o in ipairs(WM.open) do
		if o ~= id and not WM.defs[o].full then
			local q = WM.rect(o)
			-- only a window beside this one, not one across the screen
			if r.y < q.y + q.h + WM.SNAP and r.y + r.h > q.y - WM.SNAP then xs[#xs + 1] = q.x; xs[#xs + 1] = q.x + q.w end
			if r.x < q.x + q.w + WM.SNAP and r.x + r.w > q.x - WM.SNAP then ys[#ys + 1] = q.y; ys[#ys + 1] = q.y + q.h end
		end
	end
	return xs, ys
end

function WM.mousemoved(mx, my)
	if not grab then return end
	local r, def = grab.r, WM.defs[grab.id]
	local dx, dy = mx - grab.mx, my - grab.my
	if dx == 0 and dy == 0 and not grab.moved then return end
	grab.moved = true
	if not grab.size then
		local to = { x = r.x + dx, y = r.y + dy, w = r.w, h = r.h }
		local xs, ys = snapLines(grab.id, to)
		WM.setRect(grab.id, snapped(to.x, r.w, xs), snapped(to.y, r.h, ys), r.w, r.h)
		return
	end
	local sw, sh = lg.getDimensions()
	local lw, lh = least(def)
	local xs, ys = snapLines(grab.id, r)
	local bottom = max(r.y + lh, min(sh, snapped(r.y + r.h + dy, nil, ys)))
	if grab.size == "right" then
		local right = max(r.x + lw, min(sw, snapped(r.x + r.w + dx, nil, xs)))
		WM.setRect(grab.id, r.x, r.y, right - r.x, bottom - r.y)
	else
		local left = min(r.x + r.w - lw, max(0, snapped(r.x + dx, nil, xs)))
		WM.setRect(grab.id, left, r.y, r.x + r.w - left, bottom - r.y)
	end
end

-- Returns true if the windows had this button.
function WM.mousereleased(mx, my, button)
	local had = held[button]
	held[button] = nil
	if grab and button == 1 then
		WM.mousemoved(mx, my)
		if grab.moved then WM.save() end
		grab = nil
		return true
	end
	return had or false
end

-- A release can be missed (the window lost focus): forget buttons that are up.
function WM.update(game)
	for b in pairs(held) do if not love.mouse.isDown(b) then held[b] = nil end end
	if grab and not love.mouse.isDown(1) then grab = nil end
	if grab then WM.mousemoved(love.mouse.getPosition()) end
	WM.sync(game)
end

function WM.wheelmoved(game, mx, my, dy, dx)
	local id = WM.at(mx, my)
	if not id then return false end
	local def, used = WM.defs[id], false
	if def.wheel then WM.view(id, function() used = def.wheel(game, dy, dx) end) end
	if not used then WM.scroll[id] = Kit.scroll(WM.scroll[id], dy, 40, WM.overflow(id)) end
	return true
end

function WM.overflow(id) return max(0, (need[id] or 0) - WM.content(id).h) end

-- Keys ---------------------------------------------------------------------------

function WM.keypressed(game, key)
	if key == "escape" then
		for i = #WM.open, 1, -1 do
			local id = WM.open[i]
			if not WM.pinned[id] then
				local used
				if WM.defs[id].key then WM.view(id, function() used = WM.defs[id].key(game, key) end) end
				if not used then WM.close(game, id) end
				return true
			end
		end
		return false
	end
	local id = WM.focus
	if not id or id ~= WM.front() and not WM.defs[id].full then return false end
	local def, used = WM.defs[id], false
	if def.key then WM.view(id, function() used = def.key(game, key) end) end
	return used and true or false
end

-- Drawing ------------------------------------------------------------------------

-- Run f with the station screens' layout (Station.frame, Station.body)
-- pointed at this window's inside.
function WM.view(id, f)
	local Station = require("src.ui.station")
	local c = WM.content(id)
	local before = Station.view
	Station.view = { x = c.x, y = c.y - (WM.scroll[id] or 0), w = c.w, h = c.h, clip = c }
	f(c)
	Station.view = before
end

local function drawFrame(game, id, r, mx, my)
	local def = WM.defs[id]
	local on = WM.focus == id and (def.full or WM.front() == id)
	local A, bar = HUD.AQUA, def.full and WM.BIG_TITLE or WM.TITLE
	-- (a big one lets the traffic show through: its panels have backs of their own)
	lg.setColor(0.02, 0.045, 0.07, def.full and 0.72 or 0.94)
	lg.rectangle("fill", r.x, r.y, r.w, r.h, 8, 8)
	lg.setColor(A[1], A[2], A[3], on and 0.2 or 0.09)
	lg.rectangle("fill", r.x, r.y, r.w, bar, 8, 8)
	lg.rectangle("fill", r.x, r.y + bar - 8, r.w, 8)
	lg.setColor(A[1], A[2], A[3], on and 0.8 or 0.35)
	lg.rectangle("line", r.x + 0.5, r.y + 0.5, r.w - 1, r.h - 1, 8, 8)
	local title = type(def.title) == "function" and def.title(game) or def.title or id
	lg.setFont(HUD.font(14)); lg.setColor(HUD.INK)
	lg.print(Kit.fit(HUD.font(14), title, r.w - 76), r.x + 12, r.y + bar / 2 - 8)
	local close, pin = buttons(r, def.full)
	local hot = inside(close, mx, my)
	lg.setColor(A[1], A[2], A[3], hot and 0.4 or 0.15); lg.rectangle("fill", close.x, close.y, close.w, close.h, 4, 4)
	lg.setColor(HUD.INK); lg.line(close.x + 6, close.y + 6, close.x + 14, close.y + 14); lg.line(close.x + 14, close.y + 6, close.x + 6, close.y + 14)
	if def.full then return end
	hot = inside(pin, mx, my)
	local pinned = WM.pinned[id]
	lg.setColor(A[1], A[2], A[3], pinned and 0.55 or hot and 0.4 or 0.15); lg.rectangle("fill", pin.x, pin.y, pin.w, pin.h, 4, 4)
	-- (a pin: its head, and the point under it)
	lg.setColor(HUD.INK); lg.circle(pinned and "fill" or "line", pin.x + 10, pin.y + 7.5, 3.5); lg.line(pin.x + 10, pin.y + 11, pin.x + 10, pin.y + 16)
	lg.setColor(A[1], A[2], A[3], 0.5)
	for k = 4, 10, 3 do
		lg.line(r.x + r.w - k - 2, r.y + r.h - 3, r.x + r.w - 3, r.y + r.h - k - 2)
		lg.line(r.x + k + 2, r.y + r.h - 3, r.x + 3, r.y + r.h - k - 2)
	end
end

-- The room in a big window's title bar, between its title and the x.
function WM.headerRect(game, id)
	local r, def = WM.rect(id), WM.defs[id]
	local title = type(def.title) == "function" and def.title(game) or def.title
	local x = r.x + 12 + HUD.font(14):getWidth(title) + 18
	return { x = x, y = r.y + 5, w = r.x + r.w - 38 - x, h = WM.BIG_TITLE - 10 }
end

function WM.draw(game)
	local mx, my = love.mouse.getPosition()
	local top = WM.at(mx, my)
	lg.setLineWidth(1)
	for i = 1, #WM.open do
		local id = WM.open[i]
		if id then
			local def, r = WM.defs[id], WM.rect(id)
			drawFrame(game, id, r, mx, my)
			local c = WM.content(id)
			WM.scroll[id] = max(0, min(WM.scroll[id] or 0, WM.overflow(id)))
			-- only the window under the pointer sees it, and only inside its
			-- frame, so nothing lights up through the window above
			Kit.pointer(id == top and inside(c, mx, my))
			Kit.clip(c.x, c.y, c.w, c.h)
			WM.view(id, function() need[id] = def.draw(game, c) end)
			Kit.unclip()
			Kit.pointer(true)
			if def.header then def.header(game, WM.headerRect(game, id), id == top) end
			local over = WM.overflow(id)
			if over > 0 then
				local bh = max(20, c.h * c.h / (c.h + over))
				lg.setColor(HUD.AQUA[1], HUD.AQUA[2], HUD.AQUA[3], 0.5)
				lg.rectangle("fill", r.x + r.w - 7, c.y + (c.h - bh) * (WM.scroll[id] / over), 4, bh, 2, 2)
			end
		end
	end
	lg.setColor(1, 1, 1)
end

return WM
