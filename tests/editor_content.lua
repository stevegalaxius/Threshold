-- New content made in the Shipyard (F2), end to end: a hull, a weapon
-- module and an icon drawn in the editor, exported into the namesake
-- folders, loaded back the way a restart loads them, then flown with the
-- weapon fitted and the icon on the module's item. Runs headless through
-- the editor's own functions (no clicks), into a throwaway mod folder it
-- deletes after. love . --editortest; also part of love . --test.
return function(game)
	local data = require("src.data")
	local Editor = require("src.editor.init")
	local E = Editor.state
	local Export = require("src.editor.export")
	local Icons = require("src.icons")

	local FOLDER = "mods/_editortest/data"
	local savedFolder = Export.FOLDER
	local function rmrf(path)
		local info = love.filesystem.getInfo(path)
		if not info then return end
		if info.type == "directory" then
			for _, name in ipairs(love.filesystem.getDirectoryItems(path)) do rmrf(path .. "/" .. name) end
		end
		love.filesystem.remove(path)
	end
	rmrf("mods/_editortest")
	Export.FOLDER = FOLDER
	Export.refresh()

	local ok, err = xpcall(function()
		-- 1. a weapon module, saved where the Weapons tab saves by default
		E.newDesign("weapon")
		E.design.id, E.design.name = "edtest_gun_s", "Editor Test Gun"
		E.design.module.maker = "Editor Test"
		-- sized for the first hardpoint of a hull that has one
		local baseId
		for _, id in ipairs(data.list.hulls) do
			for _, s in ipairs(data.hulls[id].slots) do
				if s.family == "hardpoint" then baseId, E.design.module.size = id, s.size break end
			end
			if baseId then break end
		end
		assert(baseId, "no hull has a hardpoint")
		assert(E.define(), "the new weapon doesn't register")
		local path, werr = Export.write(E.design)
		assert(path, "weapon export failed: " .. tostring(werr))
		assert(data.inGame(Export.path(E.design.folder) .. "/x.lua"), "a new weapon saves to workspace (" .. tostring(E.design.folder) .. "), not the game")

		-- 2. a hull: a new design on the first hull's stats, one drawn part,
		-- the new gun in its first hardpoint
		E.newDesign("hull")
		E.design.id, E.design.name = "edtest_hull", "Editor Test Hull"
		E.setBase(baseId)
		E.design.parts = { { name = "body", shape = { -20, -10, 20, -10, 26, 0, 20, 10, -20, 10 } } }
		local hp
		for i, s in ipairs(E.design.slots) do
			if s.family == "hardpoint" then hp = i break end
		end
		assert(hp, "the base hull " .. tostring(E.design.base) .. " has no hardpoint")
		E.design.loadout[hp] = "edtest_gun_s"
		assert(E.define(), "the new hull doesn't register")
		path, werr = Export.write(E.design)
		assert(path, "hull export failed: " .. tostring(werr))
		assert(data.inGame(Export.path(E.design.folder) .. "/x.lua"), "a new hull saves to workspace (" .. tostring(E.design.folder) .. "), not the game")

		-- 3. an icon for the gun's item, one parametric solid
		assert(data.items.edtest_gun_s, "the new weapon has no item")
		E.newIcon("edtest_gun_s")
		E.addIconShape("cylinder")
		E.design.w, E.design.h = E.design.w or 2, E.design.h or 1
		assert(E.define(), "the new icon doesn't register")
		path, werr = Export.write(E.design)
		assert(path, "icon export failed: " .. tostring(werr))
		assert(data.inGame(Export.path(E.design.folder) .. "/x.lua"), "a new icon saves to workspace, not the game")

		-- 4. a non-weapon module has no editor tab: it's a hand-written file
		-- in modules/ (docs/content.md)
		love.filesystem.createDirectory(FOLDER .. "/modules")
		love.filesystem.write(FOLDER .. "/modules/edtest_engine.lua", [[
module {
	id = "edtest_engine", name = "Editor Test Engine", maker = "Editor Test",
	family = "engine", size = "S", mass = 6, powerDraw = 2, thrust = 440, turn = 250, price = 3200,
}
]])

		-- 5. forget them and load the data again, as a restart does
		data.hulls.edtest_hull, data.modules.edtest_gun_s, data.items.edtest_gun_s, data.icons.edtest_gun_s = nil, nil, nil, nil
		data.load()
		local h, m = data.hulls.edtest_hull, data.modules.edtest_gun_s
		assert(h, "the exported hull doesn't load")
		assert(m and m.art and #m.art.parts == 2, "the exported weapon doesn't load with its art")
		assert(data.items.edtest_gun_s, "the exported weapon has no item after loading")
		assert(data.icons.edtest_gun_s and Icons.get("edtest_gun_s"), "the exported icon doesn't load")
		assert(data.modules.edtest_engine and data.items.edtest_engine, "a hand-written engine module doesn't load")
		assert(h.loadout[hp] == "edtest_gun_s", "the hull lost its gun on loading")

		-- 6. fly it
		game:spawnPlayer("edtest_hull")
		assert(game.playerHull == "edtest_hull", "can't fly the new hull")
		local fitted = false
		for _, id in pairs(game.player.loadout or {}) do if id == "edtest_gun_s" then fitted = true end end
		assert(fitted, "the new hull flies without its gun")
		for _ = 1, 120 do game:step(1 / 120) end
		assert(not game.player.dead, "the new hull died within a second")
	end, debug.traceback)

	-- clean up whatever happened
	rmrf("mods/_editortest")
	Export.FOLDER = savedFolder
	Export.refresh()
	data.hulls.edtest_hull, data.modules.edtest_gun_s, data.items.edtest_gun_s, data.icons.edtest_gun_s = nil, nil, nil, nil
	data.modules.edtest_engine, data.items.edtest_engine = nil, nil
	for _, kind in ipairs({ "hulls", "modules", "items", "icons" }) do
		local list = data.list[kind]
		for i = #(list or {}), 1, -1 do if tostring(list[i]):match("^edtest_") then table.remove(list, i) end end
	end
	assert(ok, err)
	print("ok  editor content: a new hull, weapon and icon exported, reloaded and flown")
end
