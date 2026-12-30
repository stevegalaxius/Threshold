-- A billboard. Which ads show where is in data/billboards.lua.
prop {
	id = "ad_liquor", name = "Ad: State liquor",
	armor = 200,
	hold = 20,
	mass = 100,
	parts = {
		{ name = "frame", shape = { -425, -175, 425, -175, 425, 175, -425, 175 }, color = { 0.42, 0.45, 0.5 }, collide = false, lights = { { kind = "nav", color = { 1, 0.75, 0.3 }, size = 5, x = -425, y = -175 }, { kind = "nav", color = { 1, 0.75, 0.3 }, size = 5, x = 425, y = -175 } } },
		{ name = "backing", shape = { -412, -162, 412, -162, 412, 162, -412, 162 }, color = { 0.02, 0.02, 0.03 }, layer = "detail", collide = false },
		{ name = "picture", shape = { -405, -155, -145, -155, -145, 155, -405, 155 }, color = { 0.06, 0.13, 0.1 }, layer = "glow", collide = false },
		{ name = "neck", shape = { -285, -115, -255, -115, -255, -50, -285, -50 }, color = { 0.7, 0.8, 0.75 }, layer = "detail", collide = false },
		{ name = "bottle", shape = { -300, -50, -240, -50, -215, -20, -215, 105, -325, 105, -325, -20 }, color = { 0.55, 0.72, 0.65 }, layer = "detail", collide = false },
		{ name = "label", shape = { -315, 5, -225, 5, -225, 65, -315, 65 }, color = { 0.8, 0.15, 0.12 }, layer = "detail", collide = false },
		{ name = "headline", shape = { -135, -155, 405, -155, 405, 60, -135, 60 }, color = { 0.1, 0.22, 0.16 }, layer = "glow", text = "STATE RESERVE", textColor = { 0.95, 0.9, 0.75 }, collide = false },
		{ name = "small print", shape = { -135, 70, 405, 70, 405, 155, -135, 155 }, color = { 0.06, 0.13, 0.1 }, layer = "glow", text = "THE APPROVED CHOICE", textColor = { 0.95, 0.9, 0.75 }, collide = false },
	},
}
