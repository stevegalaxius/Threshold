-- A billboard. Which ads show where is in data/billboards.lua.
prop {
	id = "ad_beauty", name = "Ad: Beauty house",
	armor = 200,
	hold = 20,
	mass = 100,
	parts = {
		{ name = "frame", shape = { -425, -175, 425, -175, 425, 175, -425, 175 }, color = { 0.42, 0.45, 0.5 }, collide = false, lights = { { kind = "nav", color = { 1, 0.75, 0.3 }, size = 5, x = -425, y = -175 }, { kind = "nav", color = { 1, 0.75, 0.3 }, size = 5, x = 425, y = -175 } } },
		{ name = "backing", shape = { -412, -162, 412, -162, 412, 162, -412, 162 }, color = { 0.02, 0.02, 0.03 }, layer = "detail", collide = false },
		{ name = "picture", shape = { -405, -155, -145, -155, -145, 155, -405, 155 }, color = { 0.1, 0.07, 0.1 }, layer = "glow", collide = false },
		{ name = "jar", shape = { -335, -20, -205, -20, -205, 90, -335, 90 }, color = { 0.9, 0.8, 0.72 }, layer = "detail", collide = false },
		{ name = "lid", shape = { -345, -65, -195, -65, -195, -28, -345, -28 }, color = { 0.78, 0.6, 0.28 }, layer = "detail", collide = false },
		{ name = "label", shape = { -315, 10, -225, 10, -225, 55, -315, 55 }, color = { 0.98, 0.95, 0.9 }, layer = "detail", collide = false },
		{ name = "headline", shape = { -135, -155, 405, -155, 405, 60, -135, 60 }, color = { 0.16, 0.12, 0.17 }, layer = "glow", text = "TIMELESS", textColor = { 0.93, 0.87, 0.8 }, collide = false },
		{ name = "small print", shape = { -135, 70, 405, 70, 405, 155, -135, 155 }, color = { 0.1, 0.07, 0.1 }, layer = "glow", text = "PARIS - VENUS", textColor = { 0.93, 0.87, 0.8 }, collide = false },
	},
}
