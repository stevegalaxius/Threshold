-- A billboard. Which ads show where is in data/billboards.lua.
prop {
	id = "ad_soda", name = "Ad: Soda",
	armor = 200,
	hold = 20,
	mass = 100,
	parts = {
		{ name = "frame", shape = { -425, -175, 425, -175, 425, 175, -425, 175 }, color = { 0.42, 0.45, 0.5 }, collide = false, lights = { { kind = "nav", color = { 1, 0.75, 0.3 }, size = 5, x = -425, y = -175 }, { kind = "nav", color = { 1, 0.75, 0.3 }, size = 5, x = 425, y = -175 } } },
		{ name = "backing", shape = { -412, -162, 412, -162, 412, 162, -412, 162 }, color = { 0.02, 0.02, 0.03 }, layer = "detail", collide = false },
		{ name = "picture", shape = { -405, -155, -145, -155, -145, 155, -405, 155 }, color = { 0.05, 0.27, 0.33 }, layer = "glow", collide = false },
		{ name = "can", shape = { -320, -90, -220, -90, -220, 95, -320, 95 }, color = { 0.9, 0.22, 0.25 }, layer = "detail", collide = false },
		{ name = "can top", shape = { -320, -94, -308, -110, -232, -110, -220, -94 }, color = { 0.75, 0.78, 0.82 }, layer = "detail", collide = false },
		{ name = "stripe", shape = { -320, 25, -220, -35, -220, 5, -320, 65 }, color = { 1, 0.95, 0.9 }, layer = "detail", collide = false },
		{ name = "headline", shape = { -135, -155, 405, -155, 405, 60, -135, 60 }, color = { 0.08, 0.45, 0.55 }, layer = "glow", text = "SODA", textColor = { 1, 1, 1 }, collide = false },
		{ name = "small print", shape = { -135, 70, 405, 70, 405, 155, -135, 155 }, color = { 0.05, 0.27, 0.33 }, layer = "glow", text = "IT'S ONLY SODA", textColor = { 1, 1, 1 }, collide = false },
	},
}
