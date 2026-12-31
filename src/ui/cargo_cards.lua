--[[
	The cargo screen's item art and cards: stacks drawn in a grid, market
	tags, the hover card describing an item or module, and the tooltips over
	pickups, satellites and ships in space. Part of src/ui/cargo.lua, which
	calls require("src.ui.cargo_cards")(Cargo, trading).
]]
local data = require("src.data")
local ShipEntry = require("src.inventory.ship_entry")
local Ship = require("src.ship")
local Hold = require("src.inventory.hold")
local HUD = require("src.hud")
local Kit = require("src.ui.kit")
local Game = require("src.game")
local Hangar = require("src.ui.hangar")
local stats = require("src.stats")
local Icons = require("src.icons")
local lg = love.graphics
local floor, max, min = math.floor, math.max, math.min

return function(Cargo, trading)
-- Drawing ------------------------------------------------------------------

-- tag (at the market): { color, frame = draw a frame in that color (whose
-- it is, on the trade grid) }. Prices are in the tooltip.
local function drawStack(item, n, x, y, w, h, cs, alpha, tag, entry)
 local mx,my=Kit.mouse()
 local hover=alpha>.5 and mx>=x and my>=y and mx<x+w and my<y+h
 -- No frame: a plain cell background, with an outline only on hover.
 lg.setColor(.065,.075,.083,.98*alpha);lg.rectangle('fill',x+1,y+1,w-2,h-2)
 if hover then lg.setColor(.55,.64,.70,.9*alpha);lg.setLineWidth(1);lg.rectangle('line',x+.5,y+.5,w-1,h-1) end
	if item.kind ~= 'ship' and item.id then
		-- the item's drawn art, turned with the stack; the name sits on top
		require("src.icons").drawInRect(item.id, x, y, w, h, entry and entry.rot, alpha)
	end
	if item.kind=='ship' then
  local Paint=require('src.paint');local hull=data.hulls[item.hull]
  local paint=entry and entry.shipRecord and entry.shipRecord.color or Paint.preset(Paint.pool(hull)[1])
  Hangar.drawHull(hull,x+4,y+16,w-8,math.max(4,h-20),entry and entry.rot or false,paint,alpha)
 end
 if n>1 then
  -- Small digits tucked into the corner with a 1 px outline instead of a
  -- filled box, so only the glyph strokes themselves cover the art.
  local label=tostring(n);lg.setFont(HUD.font(13));local f=lg.getFont()
  local tx,ty=math.floor(x+5),math.floor(y+h-f:getHeight()-2)
  lg.setColor(0,0,0,.9*alpha)
  for ox=-1,1 do for oy=-1,1 do if ox~=0 or oy~=0 then lg.print(label,tx+ox,ty+oy) end end end
  lg.setColor(1,1,1,alpha);lg.print(label,tx,ty)
 end
 -- an origin tag (src/cargo_tags.lua): a small colour-coded symbol in
 -- the top-left corner (clear of the trade marker strip), outlined in black
 -- so it reads over the art without a box behind it
 local origin=entry and require('src.cargo_tags').stackSymbol(entry)
 if origin then
  local r=math.max(2.5,math.min(4,cs*.11))
  local cx,cy=x+r+6,y+r+4
  local pts
  if origin.shape=='diamond' then pts={cx,cy-r,cx+r,cy,cx,cy+r,cx-r,cy}
  elseif origin.shape=='triangle' then pts={cx,cy-r,cx+r,cy+r*.8,cx-r,cy+r*.8} end
  local c=origin.color
  lg.setLineWidth(2);lg.setColor(0,0,0,.9*alpha)
  if pts then lg.polygon('line',pts) else lg.circle('line',cx,cy,r) end
  lg.setColor(c[1],c[2],c[3],alpha)
  if pts then lg.polygon('fill',pts) else lg.circle('fill',cx,cy,r) end
  lg.setLineWidth(1)
 end
 if tag and tag.frame then
  lg.setColor(tag.color[1],tag.color[2],tag.color[3],alpha)
  lg.rectangle('fill',x+2,y+2,3,h-5) -- trade ownership marker, not a glowing frame
 end
end

local MINE, THEIRS = { 0.45, 1, 0.55 }, { 1, 0.72, 0.28 }

-- At the market: what a stack on show is worth to you, and how to draw it.
local function marketTag(side, s, owner)
	owner = owner or (side.market and "station") or s.owner or "player"
	local station = owner == "station"
	local v = station and Game.buyPrice(s) or Game.sellPrice(s)
	return { color = station and THEIRS or MINE, frame = side.trade, value = v, station = station }
end

local function clock(t)
	t = math.ceil(t)
	return ("%d:%02d"):format(floor(t / 60), t % 60)
end

local PRICE = { 0.45, 1, 0.55 }

-- price: a line in green under the stats (at the market).
-- The mouseover card: name and maker, a kind / size line, a description,
-- the stack's numbers, then price and what you can do with it.
local SIZE_NAME = { S = "Small", M = "Medium", L = "Large", any = "Any size" }
local function kindLine(item)
	local m = data.modules[item.id]
	if item.kind == "ship" then return "Ship" end
	if m then return "Module \194\183 " .. (m.computer and "Computer" or (m.family:gsub("^%l", string.upper))) end
	if item.kind == "ammo" then return "Ammo \194\183 " .. ((item.family or "?"):gsub("^%l", string.upper)) end
	if item.kind == "container" then return "Container" end
	return (item.kind and item.kind:gsub("^%l", string.upper)) or "Item"
end
local function describe(item)
	local m = data.modules[item.id]
	local d = item.description or item.desc or (m and (m.description or m.desc))
	if d then return d end
	if item.kind == "ship" then return "Includes its installed modules and cargo." end
	if item.kind == "ammo" and item.shot then
		local sh, out = item.shot, {}
		if item.family == "drone" then return "Launches a drone that fights for you and docks back afterwards." end
		if sh.damage then out[#out + 1] = ("%d damage"):format(sh.damage) end
		if sh.splash then out[#out + 1] = ("%d splash"):format(sh.splash) end
		if sh.speed then out[#out + 1] = ("speed %d"):format(sh.speed) end
		if sh.range then out[#out + 1] = ("range %d"):format(sh.range) end
		local fits = item.family == "missile" and ("Fits %s launchers of size %s or bigger."):format(item.family, item.size)
			or ("Fits %s weapons of caliber %s."):format(item.family, item.size or "?")
		return table.concat(out, " \194\183 ") .. ". " .. fits
	end
	if m then
		local out = {}
		local w = m.weapon
		if w then
			if w.fireRate then out[#out + 1] = ("%.1f shots/s"):format(w.fireRate) end
			if w.gimbal then out[#out + 1] = ("gimbal %d\194\176"):format(w.gimbal) end
			if w.chambers then out[#out + 1] = "fires " .. table.concat(w.chambers, "/") .. " ammo" end
		end
		if m.powerDraw then out[#out + 1] = ("draws %s power"):format(m.powerDraw) end
		if #out > 0 then return table.concat(out, " \194\183 ") .. "." end
	end
	return nil
end
-- Module stats, one line each, for the mouseover: { label, value, format,
-- better } where better is 1 if more is better, -1 if less is.
local MODULE_STATS = {
	{ "thrust", "Thrust", "%d kN", 1 }, { "sideThrust", "Maneuvering", "%d kN", 1 },
	{ "turn", "Turn", "%d", 1 }, { "powerOut", "Power output", "%g/s", 1 },
	{ "powerCap", "Power storage", "%d", 1 }, { "armor", "Armor", "%d", 1 },
	{ "hold", "Hold", "%d m3", 1 }, { "tractorRange", "Tractor range", "%d px", 1 },
	{ "tractorPower", "Tractor power", "%g", 1 }, { "radarRange", "Radar range", "%d px", 1 },
	{ "uplinkRange", "Uplink range", "%d px", 1 }, { "controlLimit", "Drones", "%d", 1 },
	{ "lockCone", "Lock cone", "%d\194\176", 1 }, { "predictionTime", "Lead prediction", "%gs", 1 },
	{ "lookahead", "Lookahead", "%gs", 1 },
}
local WEAPON_STATS = {
	{ "fireRate", "Fire rate", "%g/s", 1 }, { "damage", "Damage", "%g", 1 }, { "range", "Range", "%d px", 1 },
	{ "gimbal", "Gimbal", "%d\194\176", 1 }, { "spread", "Spread", "%g\194\176", -1 },
	{ "beams", "Beams", "%d", 1 }, { "capacity", "Tubes (S rounds)", "%d", 1 }, { "recoil", "Recoil", "%g", -1 }, { "powerPerShot", "Power per shot", "%g", -1 },
	{ "powerPerSecond", "Power per second", "%g", -1 },
}
local function moduleLines(m)
	local out = {}
	local w = m.weapon
	if w then
		for _, st in ipairs(WEAPON_STATS) do
			local v = w[st[1]]
			if type(v) == "number" then out[#out + 1] = { key = "w." .. st[1], label = st[2], value = v, fmt = st[3], better = st[4] } end
		end
		if w.chambers then out[#out + 1] = { label = "Fires", text = table.concat(w.chambers, " / ") .. " ammo" } end
	end
	for _, st in ipairs(MODULE_STATS) do
		local v = m[st[1]]
		if type(v) == "number" and v ~= 0 then out[#out + 1] = { key = st[1], label = st[2], value = v, fmt = st[3], better = st[4] } end
	end
	if m.flares then out[#out + 1] = { label = "Countermeasures", text = "Flares" } end
	out[#out + 1] = { key = "powerDraw", label = "Power draw", value = m.powerDraw or 0, fmt = "%g/s", better = -1 }
	return out
end
local GOOD, BAD, FLAVOR = { 0.35, 1, 0.45 }, { 1, 0.4, 0.35 }, { 1, 0.82, 0.45 }

-- A mouseover card in the style of an RPG item tooltip: name and size,
-- kind and maker, one line per stat (with the change against what's fitted
-- in green or red), flavour text, then price and what you can do.
-- Returns w, h, draw(x, y).
-- origin: a stack's origin (src/cargo_tags.lua): lines = { { label, color,
-- refused } } with a count per tag, shown above the hint in each tag's
-- colour, and maker, who made it (in place of the item's own maker)
local function card(item, n, hint, price, against, header, origin)
	local W, P = 300, 12
	local big, small, tiny = HUD.font(15), HUD.font(12), HUD.font(11)
	local m = data.modules[item.id]
	local size = item.size and (SIZE_NAME[item.size] or item.size)
	if m then
		-- the badge says what slot it takes: "Medium engine", "Small bay"
		local fam = m.family
		size = (m.size == "any" or not m.size) and (fam:gsub("^%l", string.upper)) or ((SIZE_NAME[m.size] or m.size) .. " " .. fam)
	elseif item.kind == "ammo" then
		-- ammo says what it is and its size: "Small rounds", "Medium shells"
		local WHAT = { gun = "rounds", artillery = "shells", missile = "tube", torpedo = "tube", drone = "drone" }
		local what = WHAT[item.family] or item.family or "ammo"
		size = item.size and ((SIZE_NAME[item.size] or item.size) .. " " .. what) or (what:gsub("^%l", string.upper))
	end
	-- the category badge sits above the type badge
	local category = (item.kind or "item"):gsub("^%l", string.upper)
	local lines = m and moduleLines(m) or nil
	if not m and item.kind == "ammo" and item.shot then
		-- ammo gets stat lines like a module
		lines = {}
		for _, st in ipairs({ { "damage", "Damage", "%g" }, { "splash", "Splash radius", "%g px" }, { "speed", "Speed", "%d px/s" },
			{ "accel", "Acceleration", "%d px/s2" }, { "turnRate", "Turn", "%.1f rad/s" }, { "range", "Range", "%d px" },
			{ "armTime", "Arm time", "%gs" }, { "fuse", "Proximity fuse", "%d px" }, { "pellets", "Pellets", "%d" },
			{ "knockback", "Knockback", "%d" } }) do
			local v = item.shot[st[1]]
			if type(v) == "number" then lines[#lines + 1] = { label = st[2], value = v, fmt = st[3] } end
		end
		lines[#lines + 1] = { label = "Fits", text = ("%s %s"):format(SIZE_NAME[item.size] or item.size or "?", item.family or "") }
	end
	local diff = {}
	local am = against and against ~= item.id and data.modules[against]
	if lines and am then
		local was = {}
		for _, l in ipairs(moduleLines(am)) do if l.key then was[l.key] = l.value end end
		for _, l in ipairs(lines) do if l.key then diff[l.key] = l.value - (was[l.key] or 0) end end
	end
	-- every card: the item's own description, else a placeholder
	local desc = item.description or item.desc or (m and (m.description or m.desc))
	if item.kind == "ship" and not desc then desc = describe(item) end
	if not desc then
		desc = ("Placeholder description: %s is a %s waiting on its real flavour text. This line is long enough to wrap so the layout can be checked."):format(item.name, kindLine(item):lower())
	end
	local descLines = {}
	if desc and desc ~= "" then _, descLines = small:getWrap('"' .. desc .. '"', W - P * 2) end
	-- the bar under the description: mass, and price when you're trading
	local stats = item.kind == "ship" and {} or {
		{ "Mass", ("%g t"):format(math.floor((item.mass or (m and m.mass) or 0) * n * 100 + 0.5) / 100) },
	}
	-- price joins the bar only at a market: "Buy for" / "Sells for"
	if price and item.kind ~= "ship" then
		local label, value = price:match("^(%a+ for) (.*)$")
		stats[#stats + 1] = { label or "Price", value or price, color = PRICE }
		price = nil
	end
	-- the bar's mass shows the change against the fitted module too
	if am and #stats > 0 then
		local d = (m.mass or 0) - (am.mass or 0)
		if math.abs(d) > 1e-6 then stats[1].diff, stats[1].good = (d > 0 and "+" or "-") .. ("%g t"):format(math.abs(d)), d < 0 end
	end
	local maker = origin and origin.maker or item.maker
	local olines = origin and origin.lines or {}
	local h = P + (header and 16 or 0) + 20 + 4 + ((maker or size) and 18 or 0) + (lines and (#lines * 16 + 6) or 0)
		+ (#descLines > 0 and (#descLines * 15 + 8) or 0) + (#stats > 0 and 40 or 0)

		+ (price and 20 or 0) + (hint and 24 or 0) + P - 4
	if #olines > 0 then h = h + #olines * 15 + 8 end
	return W, h, function(x, y)
		lg.setColor(0.02, 0.06, 0.09, 0.96)
		lg.rectangle("fill", x, y, W, h, 6, 6)
		lg.setColor(HUD.AQUA[1], HUD.AQUA[2], HUD.AQUA[3], 0.5)
		lg.rectangle("line", x + 0.5, y + 0.5, W - 1, h - 1, 6, 6)
		local cy = y + P
		if header then lg.setFont(tiny); lg.setColor(HUD.DIM); lg.print(header, x + P, cy); cy = cy + 16 end
		-- badges on the right: category on top, type and size under it
		local function badge(text, by, strong)
			local bw = tiny:getWidth(text) + 14
			lg.setColor(HUD.AQUA[1], HUD.AQUA[2], HUD.AQUA[3], strong and 0.25 or 0.12)
			lg.rectangle("fill", x + W - P - bw, by, bw, 16, 4, 4)
			lg.setFont(tiny); lg.setColor(strong and HUD.INK or HUD.DIM)
			lg.printf(text, x + W - P - bw, by + 2, bw, "center")
			return bw
		end
		local badgeW = item.kind ~= "ship" and badge(category, cy + 1, false) or 0
		local sizeW = size and badge(size, cy + 20, true) or 0
		-- the name in the item's own colour, as it shows in the hold
		lg.setFont(big); lg.setColor(item.kind == "ship" and HUD.AQUA or HUD.itemColor(item))
		lg.printf(item.name .. (n and n > 1 and ("  \195\151" .. n) or ""), x + P, cy, W - P * 2 - badgeW - 6, "left")
		cy = cy + 20
		-- the maker under the name, in a soft blue-grey
		if maker then
			lg.setFont(small); lg.setColor(0.62, 0.7, 0.82)
			lg.printf(maker, x + P, cy + 1, W - P * 2 - sizeW - 6, "left")
		end
		if maker or size then cy = cy + 18 end
		cy = cy + 4
		if lines then
			cy = cy + 2
			lg.setFont(small)
			for _, l in ipairs(lines) do
				lg.setColor(HUD.DIM); lg.print(l.label, x + P, cy)
				local text = l.text or l.fmt:format(l.value)
				local d = l.key and diff[l.key]
				local dx = 0
				if d and math.abs(d) > 1e-6 then
					local good = d * l.better > 0
					local ds = (d > 0 and "+" or "-") .. l.fmt:format(math.abs(d))
					lg.setColor(good and GOOD or BAD)
					lg.printf(ds, x + P, cy, W - P * 2, "right")
					dx = small:getWidth(ds) + 10
				end
				lg.setColor(HUD.INK); lg.printf(text, x + P, cy, W - P * 2 - dx, "right")
				cy = cy + 16
			end
			cy = cy + 4
		end
		if #descLines > 0 then
			cy = cy + 4
			lg.setFont(small); lg.setColor(FLAVOR)
			for _, l in ipairs(descLines) do lg.print(l, x + P, cy); cy = cy + 15 end
			cy = cy + 4
		end
		if #stats > 0 then
			lg.setColor(HUD.AQUA[1], HUD.AQUA[2], HUD.AQUA[3], 0.2)
			lg.line(x + P, cy + 4, x + W - P, cy + 4)
			local cw = (W - P * 2) / #stats
			for i, st in ipairs(stats) do
				local sx = x + P + (i - 1) * cw
				lg.setFont(tiny); lg.setColor(HUD.DIM); lg.print(st[1], sx, cy + 10)
				lg.setFont(small:getWidth(st[2]) > cw - 6 and tiny or small); lg.setColor(st.color or HUD.INK); lg.print(st[2], sx, cy + 23)
				if st.diff then
					lg.setColor(st.good and GOOD or BAD)
					lg.print(st.diff, sx + small:getWidth(st[2]) + 8, cy + 23)
				end
			end
			cy = cy + 40
		end
		if price then lg.setFont(small); lg.setColor(PRICE); lg.print(price, x + P, cy + 2); cy = cy + 20 end
		-- what the stack holds by origin, one line per tag in its colour
		if #olines > 0 then
			lg.setFont(tiny)
			for _, l in ipairs(olines) do
				local c = l.color
				lg.setColor(c[1], c[2], c[3], 1); lg.print(l.label, x + P, cy + 4)
				cy = cy + 15
			end
			cy = cy + 8
		end
		if hint then
			lg.setColor(HUD.AQUA[1], HUD.AQUA[2], HUD.AQUA[3], 0.2)
			lg.line(x + P, cy + 4, x + W - P, cy + 4)
			lg.setFont(tiny)
			lg.setColor(HUD.DIM); lg.print(hint, x + P, cy + 9)
		end
	end
end

-- against: the module id this one would replace; its own card ("Currently
-- fitted") is drawn alongside so the two can be read side by side.
local function tooltip(item, n, mx, my, hint, price, against, origin)
	local sw, sh = lg.getDimensions()
	local w, h, draw = card(item, n, hint, price, against, nil, origin)
	local x, y = min(mx + 18, sw - w - 4), min(my + 18, sh - h - 4)
	draw(x, y)
	local am = against and against ~= item.id and data.items[against]
	if am then
		local w2, h2, draw2 = card(am, 1, nil, nil, nil, "Currently fitted")
		local x2 = x + w + 6
		if x2 + w2 > sw - 4 then x2 = x - w2 - 6 end
		draw2(x2, min(y, sh - h2 - 4))
	end
end

-- Loose cargo in tractor range under the cursor, out in space: the same
-- card the hold shows, beside the pickup, with the item's icon to its left.
function Cargo.drawPickupTooltip(game)
	local k = game.hoverPickup
	local item = k and data.items[k.item]
	if not item or Cargo.covered(game) then return end
	local sx, sy = game.camera:toScreen(k.x, k.y)
	local sw, sh = lg.getDimensions()
	local w, h, draw = card(item, k.count or 1, nil, nil, nil)
	local S = 72                         -- the icon's square
	local x = min(sx + 24 + S + 6, sw - w - 4)
	local y = max(4, min(sy - h / 2, sh - h - 4))
	draw(x, y)
	local ix, iy = x - S - 6, y
	lg.setColor(0.02, 0.06, 0.09, 0.95)
	lg.rectangle("fill", ix, iy, S, S, 6, 6)
	lg.setColor(HUD.AQUA[1], HUD.AQUA[2], HUD.AQUA[3], 0.5)
	lg.setLineWidth(1)
	lg.rectangle("line", ix + 0.5, iy + 0.5, S - 1, S - 1, 6, 6)
	lg.setColor(1, 1, 1)
	Icons.drawInRect(k.item, ix, iy, S, S, nil, 1, 10)
end

-- The entity under the cursor that pick(e) accepts, out in space and
-- within the player's tractor range (like loose cargo), or nil.
local function hoveredInRange(game, pick)
	if Cargo.covered(game) or game.hoverPickup or not game.camera then return nil end
	local p = game.player
	if not (p and not p.dead and p.body) then return nil end
	local Ship = require("src.ship")
	local range = Ship.tractorRange(p)
	local mx, my = love.mouse.getPosition()
	local wx, wy = game.camera:toWorld(mx, my)
	for _, e in ipairs(game.entities or {}) do
		if e ~= p and not e.removed and not e.dead and e.body and pick(e) then
			local ex, ey = e.body:getX(), e.body:getY()
			local r = e.radius or e.halfLength or 100
			if (ex - wx) ^ 2 + (ey - wy) ^ 2 < r * r and Ship.distanceTo(p, ex, ey) <= range + r then return e end
		end
	end
end

-- A small card of { text, colour } lines beside the cursor.
local function hoverCard(lines)
	local f = HUD.font(13)
	local w = 0
	for _, l in ipairs(lines) do w = max(w, f:getWidth(l[1])) end
	local h
	w, h = w + 20, #lines * 17 + 12
	local mx, my = love.mouse.getPosition()
	local sw, sh = lg.getDimensions()
	local x, y = min(mx + 18, sw - w - 4), max(4, min(my - h / 2, sh - h - 4))
	HUD.panel(x, y, w, h)
	lg.setFont(f)
	for i, l in ipairs(lines) do lg.setColor(l[2]); lg.print(l[1], x + 10, y + 6 + (i - 1) * 17) end
end

-- A billboard under the cursor (drawn by src/render.lua, which notes where
-- each one is this frame): its ad copy.
function Cargo.drawAdTooltip(game)
	if Cargo.covered(game) or game.hoverPickup or not game.camera then return end
	local mx, my = love.mouse.getPosition()
	for _, a in ipairs(game.adsShown or {}) do
		-- (the ad's screen as drawn: a corner and its two edges, turned to its lane)
		local px, py = mx - a[1], my - a[2]
		local u = (px * a[3] + py * a[4]) / (a[3] ^ 2 + a[4] ^ 2)
		local v = (px * a[5] + py * a[6]) / (a[5] ^ 2 + a[6] ^ 2)
		if a.text and u > 0 and u < 1 and v > 0 and v < 1 then
			return hoverCard({ { a.text, HUD.INK or { 1, 1, 1 } } })
		end
	end
end

-- A satellite under the cursor: its name, kind, owner and whether it's
-- working, so you can tell one from another without docking.
local SAT_KIND = { passive = "Communications satellite", hub = "Hub satellite: fuel and supplies", news = "News satellite", fob = "Forward base" }
function Cargo.drawSatTooltip(game)
	local Sat = require("src.satellites")
	local hit = hoveredInRange(game, function(e) return e.sat end)
	local r = hit and Sat.get(game.universe, hit.sat)
	if not r then return end
	local lines = { { r.name or hit.name or "Satellite", HUD.INK or { 1, 1, 1 } },
		{ SAT_KIND[r.kind] or "Satellite", HUD.DIM } }
	if r.owner == "player" then
		lines[#lines + 1] = { ("Yours: %d cr/h while fuelled, %d earned"):format(Sat.income, r.earned or 0), HUD.AQUA }
		if (r.spent or 0) > 0 then lines[#lines + 1] = { ("Refuel fees paid: %d"):format(r.spent), HUD.DIM } end
	elseif r.owner then local place = require("src.locations").byId[r.owner]
		lines[#lines + 1] = { "Owner: " .. (place and place.name or tostring(r.owner)), HUD.DIM } end
	local lv = Sat.levers(r)
	local fuel = Sat.fuel(game.universe, r)
	lines[#lines + 1] = { lv.dock == "none" and "No docking" or "Docking open", HUD.AQUA }
	lines[#lines + 1] = fuel <= 0 and { "Low power: out of fuel", { 1, 0.45, 0.35 } }
		or { ("Fuel %d%%"):format(math.floor(fuel * 100 + 0.5)), fuel < Sat.refuelAt and { 1, 0.8, 0.35 } or HUD.DIM }
	hoverCard(lines)
end

-- A ship under the cursor: its hull and maker, who flies it and from
-- where, and how much armor it has left.
function Cargo.drawShipTooltip(game)
	local hit = hoveredInRange(game, function(e) return e.kind == "ship" and e.hull end)
	if not hit then return end
	local hull = hit.hull
	local lines = { { hull.name or hull.id or "Ship", HUD.INK or { 1, 1, 1 } } }
	local sub = table.concat({ hull.maker or "", hull.class or "" }, hull.maker and hull.class and ", " or "")
	if sub ~= "" then lines[#lines + 1] = { sub, HUD.DIM } end
	local r = hit.alifeId and game.universe and game.universe.npcs and game.universe.npcs[hit.alifeId]
	if hit.unpiloted then
		lines[#lines + 1] = { "Unmanned", HUD.DIM }
	elseif r then
		local home = r.home and require("src.locations").byId[r.home]
		lines[#lines + 1] = { (r.label or "Pilot") .. (home and (" from " .. home.name) or ""), HUD.DIM }
	end
	if require("src.combat").hostile(game, game.player, hit) then lines[#lines + 1] = { "Hostile", { 1, 0.45, 0.35 } } end
	local full = hit.stats and hit.stats.armor or 0
	if full > 0 then
		local pct = math.floor(100 * (hit.armor or full) / full + 0.5)
		lines[#lines + 1] = { ("Armor %d%%"):format(pct), pct < 35 and { 1, 0.45, 0.35 } or HUD.AQUA }
	end
	hoverCard(lines)
end

local SLOT_LABEL = { hardpoint = "HARDPOINT", bay = "BAY", engine = "ENGINE",
	reactor = "REACTOR", utility = "UTILITY", computer = "UTILITY" }


return { MINE = MINE, SLOT_LABEL = SLOT_LABEL, THEIRS = THEIRS, clock = clock, drawStack = drawStack, marketTag = marketTag, tooltip = tooltip }
end
