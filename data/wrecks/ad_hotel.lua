-- A billboard. Which ads show where is in data/billboards.lua.
prop {
	id = "ad_hotel", name = "Ad: Neptune resort",
	armor = 200,
	hold = 20,
	mass = 100,
	parts = {
		{ name = "frame", shape = { -425, -175, 425, -175, 425, 175, -425, 175 }, color = { 0.42, 0.45, 0.5 }, collide = false, lights = { { kind = "nav", color = { 1, 0.75, 0.3 }, size = 5, x = -425, y = -175 }, { kind = "nav", color = { 1, 0.75, 0.3 }, size = 5, x = 425, y = -175 } } },
		{ name = "backing", shape = { -412, -162, 412, -162, 412, 162, -412, 162 }, color = { 0.02, 0.02, 0.03 }, layer = "detail", collide = false },
		{ name = "picture", shape = { -405, -155, -145, -155, -145, 155, -405, 155 }, color = { 0.06, 0.08, 0.18 }, layer = "glow", collide = false },
		{ name = "tower", shape = { -330, -110, -210, -110, -210, 120, -330, 120 }, color = { 0.55, 0.6, 0.72 }, layer = "detail", collide = false },
		{ name = "windows 1", shape = { -315, -90, -225, -90, -225, -65, -315, -65 }, color = { 0.16, 0.2, 0.32 }, layer = "detail", collide = false },
		{ name = "windows 2", shape = { -315, -45, -225, -45, -225, -20, -315, -20 }, color = { 0.16, 0.2, 0.32 }, layer = "detail", collide = false },
		{ name = "lit window", shape = { -265, 0, -225, 0, -225, 25, -265, 25 }, color = { 1, 0.85, 0.45 }, layer = "detail", collide = false },
		{ name = "windows 3", shape = { -315, 45, -225, 45, -225, 70, -315, 70 }, color = { 0.16, 0.2, 0.32 }, layer = "detail", collide = false },
		{ name = "headline", shape = { -135, -155, 405, -155, 405, 60, -135, 60 }, color = { 0.1, 0.14, 0.3 }, layer = "glow", text = "ROOMS AVAILABLE", textColor = { 0.85, 0.9, 1 }, collide = false },
		{ name = "small print", shape = { -135, 70, 405, 70, 405, 155, -135, 155 }, color = { 0.06, 0.08, 0.18 }, layer = "glow", text = "NEPTUNE - EVERY NIGHT OF THE YEAR", textColor = { 0.85, 0.9, 1 }, collide = false },
	},
}
