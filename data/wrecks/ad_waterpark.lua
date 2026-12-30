-- A billboard. Which ads show where is in data/billboards.lua.
prop {
	id = "ad_waterpark", name = "Ad: Family resort",
	armor = 200,
	hold = 20,
	mass = 100,
	parts = {
		{ name = "frame", shape = { -425, -175, 425, -175, 425, 175, -425, 175 }, color = { 0.42, 0.45, 0.5 }, collide = false, lights = { { kind = "nav", color = { 1, 0.75, 0.3 }, size = 5, x = -425, y = -175 }, { kind = "nav", color = { 1, 0.75, 0.3 }, size = 5, x = 425, y = -175 } } },
		{ name = "backing", shape = { -412, -162, 412, -162, 412, 162, -412, 162 }, color = { 0.02, 0.02, 0.03 }, layer = "detail", collide = false },
		{ name = "picture", shape = { -405, -155, -145, -155, -145, 155, -405, 155 }, color = { 0.06, 0.24, 0.42 }, layer = "glow", collide = false },
		{ name = "sun", shape = { -177, -65, -182, -46, -196, -32, -215, -27, -234, -32, -248, -46, -253, -65, -248, -84, -234, -98, -215, -103, -196, -98, -182, -84 }, color = { 1, 0.82, 0.25 }, layer = "detail", collide = false },
		{ name = "slide", shape = { -370, -90, -335, -90, -300, 10, -200, 45, -200, 75, -320, 40 }, color = { 0.95, 0.4, 0.3 }, layer = "detail", collide = false },
		{ name = "water", shape = { -385, 70, -345, 55, -305, 70, -265, 55, -225, 70, -185, 55, -155, 70, -155, 130, -385, 130 }, color = { 0.35, 0.8, 0.95 }, layer = "detail", collide = false },
		{ name = "headline", shape = { -135, -155, 405, -155, 405, 60, -135, 60 }, color = { 0.1, 0.4, 0.7 }, layer = "glow", text = "BRING THE KIDS", textColor = { 1, 0.95, 0.45 }, collide = false },
		{ name = "small print", shape = { -135, 70, 405, 70, 405, 155, -135, 155 }, color = { 0.06, 0.24, 0.42 }, layer = "glow", text = "EUROPA - ALL MAJOR DEBTS ACCEPTED", textColor = { 1, 0.95, 0.45 }, collide = false },
	},
}
