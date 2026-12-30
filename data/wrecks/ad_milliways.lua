-- A billboard. Which ads show where is in data/billboards.lua.
prop {
	id = "ad_milliways", name = "Ad: Milliways",
	armor = 200,
	hold = 20,
	mass = 100,
	parts = {
		{ name = "frame", shape = { -425, -175, 425, -175, 425, 175, -425, 175 }, color = { 0.42, 0.45, 0.5 }, collide = false, lights = { { kind = "nav", color = { 1, 0.75, 0.3 }, size = 5, x = -425, y = -175 }, { kind = "nav", color = { 1, 0.75, 0.3 }, size = 5, x = 425, y = -175 } } },
		{ name = "backing", shape = { -412, -162, 412, -162, 412, 162, -412, 162 }, color = { 0.02, 0.02, 0.03 }, layer = "detail", collide = false },
		{ name = "picture", shape = { -405, -155, -145, -155, -145, 155, -405, 155 }, color = { 0.07, 0.06, 0.06 }, layer = "glow", collide = false },
		{ name = "plate", shape = { -182, 10, -187, 40, -203, 67, -226, 86, -255, 97, -285, 97, -314, 86, -337, 67, -353, 40, -358, 10, -353, -20, -337, -47, -314, -66, -285, -77, -255, -77, -226, -66, -203, -47, -187, -20 }, color = { 0.9, 0.9, 0.88 }, layer = "detail", collide = false },
		{ name = "dish", shape = { -214, 10, -220, 34, -235, 54, -258, 65, -282, 65, -305, 54, -320, 34, -326, 10, -320, -14, -305, -34, -282, -45, -258, -45, -235, -34, -220, -14 }, color = { 0.7, 0.68, 0.66 }, layer = "detail", collide = false },
		{ name = "fork", shape = { -378, -80, -368, -80, -368, 95, -378, 95 }, color = { 0.75, 0.78, 0.82 }, layer = "detail", collide = false },
		{ name = "knife", shape = { -172, -80, -160, -80, -160, 95, -172, 95 }, color = { 0.75, 0.78, 0.82 }, layer = "detail", collide = false },
		{ name = "headline", shape = { -135, -155, 405, -155, 405, 60, -135, 60 }, color = { 0.12, 0.1, 0.1 }, layer = "glow", text = "MILLIWAYS", textColor = { 0.95, 0.75, 0.45 }, collide = false },
		{ name = "small print", shape = { -135, 70, 405, 70, 405, 155, -135, 155 }, color = { 0.07, 0.06, 0.06 }, layer = "glow", text = "DINNER WITH A VIEW - PLUTO", textColor = { 0.95, 0.75, 0.45 }, collide = false },
	},
}
