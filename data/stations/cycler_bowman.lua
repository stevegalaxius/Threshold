-- Bowman Atmospherics' cycler: a tank train. Pressure spheres of Uranus gas
-- ride between the engines and the berths, with pipes run the length of the hull.
-- +x is the way it flies. Parts with role = "engine" are main bells (they burn
-- aft), role = "retro" braking ones (they burn ahead). Open and edit in the Shipyard (F2).
station {
	id = "cycler_bowman", name = "Bowman tank cycler",
	role = "shipyard",
	color = { 0.5, 0.6, 0.6 },
	turrets = {
		{ module = "gun_m_base", turn = 120, x = 2906, y = -40 },
		{ module = "gun_m_base", turn = 120, x = -2826, y = 372 },
		{ module = "gun_m_base", turn = 120, x = -172, y = -398 },
		{ module = "gun_m_base", turn = 120, x = -1638, y = -557 },
		{ module = "gun_m_base", turn = 120, x = -817, y = 409 },
		{ module = "gun_m_base", turn = 120, x = -2496, y = -416 },
		{ module = "gun_m_base", turn = 120, x = -2006, y = 227 },
	},
	services = { "market", "shipyard", "hangar", "repair" },
	rotors = {
		hab = { over = true, spin = 0.11, x = 2380, y = 0 },
	},
	berths = {
		{ heading = 270, size = 200, x = 170, y = -285 },
		{ heading = 90, size = 200, x = 170, y = 285 },
		{ heading = 270, size = 200, x = 500, y = -285 },
		{ heading = 90, size = 200, x = 500, y = 285 },
		{ heading = 270, size = 200, x = 830, y = -285 },
		{ heading = 90, size = 200, x = 830, y = 285 },
		{ heading = 270, size = 200, x = 1160, y = -285 },
		{ heading = 90, size = 200, x = 1160, y = 285 },
		{ heading = 270, size = 200, x = 1490, y = -285 },
		{ heading = 90, size = 200, x = 1490, y = 285 },
		{ heading = 270, size = 200, x = 1820, y = -285 },
		{ heading = 90, size = 200, x = 1820, y = 285 },
	},
	parts = {
		{ name = "spine", shape = { -2050, -62, 2350, -62, 2350, 62, -2050, 62 }, shade = 0.7 },
		{ name = "pipe -40", shape = { -2000, -49, 2300, -49, 2300, -31, -2000, -31 }, shade = 0.75, color = { 0.4, 0.66, 0.68 }, layer = "detail", collide = false },
		{ name = "pipe 0", shape = { -2000, -9, 2300, -9, 2300, 9, -2000, 9 }, shade = 0.75, color = { 0.95, 0.72, 0.2 }, layer = "detail", collide = false },
		{ name = "pipe 40", shape = { -2000, 31, 2300, 31, 2300, 49, -2000, 49 }, shade = 0.75, color = { 0.4, 0.66, 0.68 }, layer = "detail", collide = false },
		{ name = "tank 0", shape = { -1429.6, -275.7, -1442.7, -218.5, -1468.2, -165.6, -1504.7, -119.7, -1550.6, -83.2, -1603.5, -57.7, -1660.7, -44.6, -1719.3, -44.6, -1776.5, -57.7, -1829.4, -83.2, -1875.3, -119.7, -1911.8, -165.6, -1937.3, -218.5, -1950.4, -275.7, -1950.4, -334.3, -1937.3, -391.5, -1911.8, -444.4, -1875.3, -490.3, -1829.4, -526.8, -1776.5, -552.3, -1719.3, -565.4, -1660.7, -565.4, -1603.5, -552.3, -1550.6, -526.8, -1504.7, -490.3, -1468.2, -444.4, -1442.7, -391.5, -1429.6, -334.3 }, shade = 0.85, color = { 0.8, 0.84, 0.82 }, mirror = true, lights = {
			{ color = { 0.5, 1, 0.9 }, kind = "window", size = 9, x = -1690, y = -90 },
		} },
		{ name = "tank band 0", shape = { -1952, -322, -1428, -322, -1428, -288, -1952, -288 }, color = { 0.2, 0.6, 0.6 }, layer = "detail", mirror = true, collide = false },
		{ name = "tank cap 0", shape = { -1621.8, -289.4, -1635.3, -261.4, -1659.6, -241.9, -1690, -235, -1720.4, -241.9, -1744.7, -261.4, -1758.2, -289.4, -1758.2, -320.6, -1744.7, -348.6, -1720.4, -368.1, -1690, -375, -1659.6, -368.1, -1635.3, -348.6, -1621.8, -320.6 }, shade = 0.7, color = { 0.8, 0.84, 0.82 }, layer = "detail", mirror = true, collide = false },
		{ name = "tank yoke 0", shape = { -1428, -420, -1362, -420, -1362, 420, -1428, 420 }, shade = 0.85, lights = {
			{ color = { 0.95, 0.72, 0.2 }, kind = "strobe", rate = 0.5, phase = 0, size = 10, x = -1395, y = -410 },
			{ color = { 0.95, 0.72, 0.2 }, kind = "strobe", rate = 0.5, phase = 0, size = 10, x = -1395, y = 410 },
		} },
		{ name = "tank 1", shape = { -839.6, -275.7, -852.7, -218.5, -878.2, -165.6, -914.7, -119.7, -960.6, -83.2, -1013.5, -57.7, -1070.7, -44.6, -1129.3, -44.6, -1186.5, -57.7, -1239.4, -83.2, -1285.3, -119.7, -1321.8, -165.6, -1347.3, -218.5, -1360.4, -275.7, -1360.4, -334.3, -1347.3, -391.5, -1321.8, -444.4, -1285.3, -490.3, -1239.4, -526.8, -1186.5, -552.3, -1129.3, -565.4, -1070.7, -565.4, -1013.5, -552.3, -960.6, -526.8, -914.7, -490.3, -878.2, -444.4, -852.7, -391.5, -839.6, -334.3 }, shade = 0.85, color = { 0.8, 0.84, 0.82 }, mirror = true, lights = {
			{ color = { 0.5, 1, 0.9 }, kind = "window", size = 9, x = -1100, y = -90 },
		} },
		{ name = "tank band 1", shape = { -1362, -322, -838, -322, -838, -288, -1362, -288 }, color = { 0.2, 0.6, 0.6 }, layer = "detail", mirror = true, collide = false },
		{ name = "tank cap 1", shape = { -1031.8, -289.4, -1045.3, -261.4, -1069.6, -241.9, -1100, -235, -1130.4, -241.9, -1154.7, -261.4, -1168.2, -289.4, -1168.2, -320.6, -1154.7, -348.6, -1130.4, -368.1, -1100, -375, -1069.6, -368.1, -1045.3, -348.6, -1031.8, -320.6 }, shade = 0.7, color = { 0.8, 0.84, 0.82 }, layer = "detail", mirror = true, collide = false },
		{ name = "tank yoke 1", shape = { -838, -420, -772, -420, -772, 420, -838, 420 }, shade = 0.85, lights = {
			{ color = { 0.95, 0.72, 0.2 }, kind = "strobe", rate = 0.5, phase = 0.333, size = 10, x = -805, y = -410 },
			{ color = { 0.95, 0.72, 0.2 }, kind = "strobe", rate = 0.5, phase = 0.333, size = 10, x = -805, y = 410 },
		} },
		{ name = "tank 2", shape = { -249.6, -275.7, -262.7, -218.5, -288.2, -165.6, -324.7, -119.7, -370.6, -83.2, -423.5, -57.7, -480.7, -44.6, -539.3, -44.6, -596.5, -57.7, -649.4, -83.2, -695.3, -119.7, -731.8, -165.6, -757.3, -218.5, -770.4, -275.7, -770.4, -334.3, -757.3, -391.5, -731.8, -444.4, -695.3, -490.3, -649.4, -526.8, -596.5, -552.3, -539.3, -565.4, -480.7, -565.4, -423.5, -552.3, -370.6, -526.8, -324.7, -490.3, -288.2, -444.4, -262.7, -391.5, -249.6, -334.3 }, shade = 0.85, color = { 0.8, 0.84, 0.82 }, mirror = true, lights = {
			{ color = { 0.5, 1, 0.9 }, kind = "window", size = 9, x = -510, y = -90 },
		} },
		{ name = "tank band 2", shape = { -772, -322, -248, -322, -248, -288, -772, -288 }, color = { 0.2, 0.6, 0.6 }, layer = "detail", mirror = true, collide = false },
		{ name = "tank cap 2", shape = { -441.8, -289.4, -455.3, -261.4, -479.6, -241.9, -510, -235, -540.4, -241.9, -564.7, -261.4, -578.2, -289.4, -578.2, -320.6, -564.7, -348.6, -540.4, -368.1, -510, -375, -479.6, -368.1, -455.3, -348.6, -441.8, -320.6 }, shade = 0.7, color = { 0.8, 0.84, 0.82 }, layer = "detail", mirror = true, collide = false },
		{ name = "tank yoke 2", shape = { -248, -420, -182, -420, -182, 420, -248, 420 }, shade = 0.85, lights = {
			{ color = { 0.95, 0.72, 0.2 }, kind = "strobe", rate = 0.5, phase = 0.667, size = 10, x = -215, y = -410 },
			{ color = { 0.95, 0.72, 0.2 }, kind = "strobe", rate = 0.5, phase = 0.667, size = 10, x = -215, y = 410 },
		} },
		{ name = "valve house 0", shape = { 301, -128, 369, -128, 383, -114, 383, 114, 369, 128, 301, 128, 287, 114, 287, -114 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 335, y = -98 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 335, y = 98 },
		} },
		{ name = "valve stripe 0", shape = { 287, -8, 383, -8, 383, 8, 287, 8 }, shade = 0.8, color = { 0.95, 0.72, 0.2 }, layer = "detail", collide = false },
		{ name = "valve house 1", shape = { 631, -128, 699, -128, 713, -114, 713, 114, 699, 128, 631, 128, 617, 114, 617, -114 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 665, y = -98 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 665, y = 98 },
		} },
		{ name = "valve stripe 1", shape = { 617, -8, 713, -8, 713, 8, 617, 8 }, shade = 0.8, color = { 0.95, 0.72, 0.2 }, layer = "detail", collide = false },
		{ name = "valve house 2", shape = { 961, -128, 1029, -128, 1043, -114, 1043, 114, 1029, 128, 961, 128, 947, 114, 947, -114 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 995, y = -98 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 995, y = 98 },
		} },
		{ name = "valve stripe 2", shape = { 947, -8, 1043, -8, 1043, 8, 947, 8 }, shade = 0.8, color = { 0.95, 0.72, 0.2 }, layer = "detail", collide = false },
		{ name = "valve house 3", shape = { 1291, -128, 1359, -128, 1373, -114, 1373, 114, 1359, 128, 1291, 128, 1277, 114, 1277, -114 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1325, y = -98 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1325, y = 98 },
		} },
		{ name = "valve stripe 3", shape = { 1277, -8, 1373, -8, 1373, 8, 1277, 8 }, shade = 0.8, color = { 0.95, 0.72, 0.2 }, layer = "detail", collide = false },
		{ name = "valve house 4", shape = { 1621, -128, 1689, -128, 1703, -114, 1703, 114, 1689, 128, 1621, 128, 1607, 114, 1607, -114 }, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1655, y = -98 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1655, y = 98 },
		} },
		{ name = "valve stripe 4", shape = { 1607, -8, 1703, -8, 1703, 8, 1607, 8 }, shade = 0.8, color = { 0.95, 0.72, 0.2 }, layer = "detail", collide = false },
		{ name = "hab spoke 1", shape = { 2432.2, 15.1, 2641.1, 135.7, 2628.1, 158.3, 2419.2, 37.7 }, shade = 0.82, rotor = "hab" },
		{ name = "hab spoke 2", shape = { 2393, 52.8, 2393, 294, 2367, 294, 2367, 52.8 }, shade = 0.82, rotor = "hab" },
		{ name = "hab spoke 3", shape = { 2340.8, 37.7, 2131.9, 158.3, 2118.9, 135.7, 2327.8, 15.1 }, shade = 0.82, rotor = "hab" },
		{ name = "hab spoke 4", shape = { 2327.8, -15.1, 2118.9, -135.7, 2131.9, -158.3, 2340.8, -37.7 }, shade = 0.82, rotor = "hab" },
		{ name = "hab spoke 5", shape = { 2367, -52.8, 2367, -294, 2393, -294, 2393, -52.8 }, shade = 0.82, rotor = "hab" },
		{ name = "hab spoke 6", shape = { 2419.2, -37.7, 2628.1, -158.3, 2641.1, -135.7, 2432.2, -15.1 }, shade = 0.82, rotor = "hab" },
		{ name = "hab ring 1", shape = { 2755, 0, 2751.8, 48.9, 2742.2, 97.1, 2726.5, 143.5, 2704.8, 187.5, 2626.8, 142.5, 2643.3, 109.1, 2655.3, 73.8, 2662.6, 37.2, 2665, 0 }, shade = 1.05, rotor = "hab", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2730.3, y = 30.6 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2719.6, y = 91 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2698.7, y = 148.6 },
		} },
		{ name = "hab ring 2", shape = { 2704.8, 187.5, 2677.5, 228.3, 2645.2, 265.2, 2608.3, 297.5, 2567.5, 324.8, 2522.5, 246.8, 2553.5, 226.1, 2581.5, 201.5, 2606.1, 173.5, 2626.8, 142.5 }, shade = 0.95, rotor = "hab", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2668, y = 201.7 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2628.6, y = 248.6 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2581.7, y = 288 },
		} },
		{ name = "hab ring 3", shape = { 2567.5, 324.8, 2523.5, 346.5, 2477.1, 362.2, 2428.9, 371.8, 2380, 375, 2380, 285, 2417.2, 282.6, 2453.8, 275.3, 2489.1, 263.3, 2522.5, 246.8 }, shade = 1.05, rotor = "hab", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2528.6, y = 318.7 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2471, y = 339.6 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2410.6, y = 350.3 },
		} },
		{ name = "hab ring 4", shape = { 2380, 375, 2331.1, 371.8, 2282.9, 362.2, 2236.5, 346.5, 2192.5, 324.8, 2237.5, 246.8, 2270.9, 263.3, 2306.2, 275.3, 2342.8, 282.6, 2380, 285 }, shade = 0.95, rotor = "hab", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2349.4, y = 350.3 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2289, y = 339.6 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2231.4, y = 318.7 },
		} },
		{ name = "hab ring 5", shape = { 2192.5, 324.8, 2151.7, 297.5, 2114.8, 265.2, 2082.5, 228.3, 2055.2, 187.5, 2133.2, 142.5, 2153.9, 173.5, 2178.5, 201.5, 2206.5, 226.1, 2237.5, 246.8 }, shade = 1.05, rotor = "hab", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2178.3, y = 288 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2131.4, y = 248.6 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2092, y = 201.7 },
		} },
		{ name = "hab ring 6", shape = { 2055.2, 187.5, 2033.5, 143.5, 2017.8, 97.1, 2008.2, 48.9, 2005, 0, 2095, 0, 2097.4, 37.2, 2104.7, 73.8, 2116.7, 109.1, 2133.2, 142.5 }, shade = 0.95, rotor = "hab", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2061.3, y = 148.6 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2040.4, y = 91 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2029.7, y = 30.6 },
		} },
		{ name = "hab ring 7", shape = { 2005, 0, 2008.2, -48.9, 2017.8, -97.1, 2033.5, -143.5, 2055.2, -187.5, 2133.2, -142.5, 2116.7, -109.1, 2104.7, -73.8, 2097.4, -37.2, 2095, 0 }, shade = 1.05, rotor = "hab", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2029.7, y = -30.6 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2040.4, y = -91 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2061.3, y = -148.6 },
		} },
		{ name = "hab ring 8", shape = { 2055.2, -187.5, 2082.5, -228.3, 2114.8, -265.2, 2151.7, -297.5, 2192.5, -324.8, 2237.5, -246.8, 2206.5, -226.1, 2178.5, -201.5, 2153.9, -173.5, 2133.2, -142.5 }, shade = 0.95, rotor = "hab", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2092, y = -201.7 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2131.4, y = -248.6 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2178.3, y = -288 },
		} },
		{ name = "hab ring 9", shape = { 2192.5, -324.8, 2236.5, -346.5, 2282.9, -362.2, 2331.1, -371.8, 2380, -375, 2380, -285, 2342.8, -282.6, 2306.2, -275.3, 2270.9, -263.3, 2237.5, -246.8 }, shade = 1.05, rotor = "hab", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2231.4, y = -318.7 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2289, y = -339.6 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2349.4, y = -350.3 },
		} },
		{ name = "hab ring 10", shape = { 2380, -375, 2428.9, -371.8, 2477.1, -362.2, 2523.5, -346.5, 2567.5, -324.8, 2522.5, -246.8, 2489.1, -263.3, 2453.8, -275.3, 2417.2, -282.6, 2380, -285 }, shade = 0.95, rotor = "hab", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2410.6, y = -350.3 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2471, y = -339.6 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2528.6, y = -318.7 },
		} },
		{ name = "hab ring 11", shape = { 2567.5, -324.8, 2608.3, -297.5, 2645.2, -265.2, 2677.5, -228.3, 2704.8, -187.5, 2626.8, -142.5, 2606.1, -173.5, 2581.5, -201.5, 2553.5, -226.1, 2522.5, -246.8 }, shade = 1.05, rotor = "hab", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2581.7, y = -288 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2628.6, y = -248.6 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2668, y = -201.7 },
		} },
		{ name = "hab ring 12", shape = { 2704.8, -187.5, 2726.5, -143.5, 2742.2, -97.1, 2751.8, -48.9, 2755, 0, 2665, 0, 2662.6, -37.2, 2655.3, -73.8, 2643.3, -109.1, 2626.8, -142.5 }, shade = 0.95, rotor = "hab", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2698.7, y = -148.6 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2719.6, y = -91 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2730.3, y = -30.6 },
		} },
		{ name = "bow lock", shape = { 2330, -56, 2790, -56, 2790, 56, 2330, 56 }, shade = 0.85 },
		{ name = "hab hub", shape = { 2465, 22.8, 2442.2, 62.2, 2402.8, 85, 2357.2, 85, 2317.8, 62.2, 2295, 22.8, 2295, -22.8, 2317.8, -62.2, 2357.2, -85, 2402.8, -85, 2442.2, -62.2, 2465, -22.8 }, shade = 1.15, rotor = "hab", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2380, y = -44 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 2380, y = 44 },
		} },
		{ name = "bow cab", shape = { 2760, -150, 2880, -110, 2930, -40, 2930, 40, 2880, 110, 2760, 150 }, shade = 1.1, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 10, x = 2895, y = -40 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 10, x = 2895, y = 0 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 10, x = 2895, y = 40 },
			{ kind = "strobe", rate = 0.8, phase = 0, size = 22, x = 2790, y = 0 },
		} },
		{ name = "bow band", shape = { 2775, -140, 2800, -140, 2800, 140, 2775, 140 }, shade = 0.8, color = { 0.95, 0.72, 0.2 }, layer = "detail", collide = false },
		{ name = "braking bottle", shape = { 2730, -250, 2820, -250, 2850, -220, 2850, -195, 2820, -165, 2730, -165, 2700, -195, 2700, -220 }, shade = 0.75, color = { 0.8, 0.84, 0.82 }, mirror = true, lights = {
			{ kind = "nav", size = 24, x = 2740, y = -240 },
		} },
		{ name = "braking bell", shape = { 2905, -241, 2850.6, -224, 2850.6, -190, 2905, -173 }, color = { 0.46, 0.48, 0.52 }, role = "retro", mirror = true },
		{ name = "dock", shape = { -166, 62, 66, 62, 80, 76, 80, 316, 66, 330, -166, 330, -180, 316, -180, 76 }, shade = 0.9, dock = true, dockHeading = 90, lights = {
			{ color = { 0.4, 1, 0.5 }, kind = "strobe", rate = 0.7, size = 8, x = -162, y = 316 },
			{ color = { 0.4, 1, 0.5 }, kind = "strobe", rate = 0.7, size = 8, x = 62, y = 316 },
		} },
		{ name = "pump house", shape = { -156, -330, 56, -330, 80, -306, 80, -86, 56, -62, -156, -62, -180, -86, -180, -306 }, shade = 0.9, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -130, y = -200 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -88, y = -200 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -46, y = -200 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = -4, y = -200 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 38, y = -200 },
		} },
		{ name = "stern frame", shape = { -2030, -230, -2150, -420, -2520, -420, -2520, 420, -2150, 420, -2030, 230 }, shade = 0.85, lights = {
			{ kind = "nav", size = 24, x = -2200, y = -405 },
			{ kind = "nav", size = 24, x = -2200, y = 405 },
		} },
		{ name = "heat exchanger", shape = { -2460, -360, -2200, -360, -2200, -60, -2460, -60 }, shade = 0.55, layer = "detail", mirror = true, collide = false },
		{ name = "stern band", shape = { -2170, -400, -2145, -400, -2145, 400, -2170, 400 }, shade = 0.8, color = { 0.95, 0.72, 0.2 }, layer = "detail", collide = false },
		{ name = "main bell collar", shape = { -2620, 111, -2470, 111, -2470, 309, -2620, 309 }, color = { 0.46, 0.48, 0.52 }, mirror = true },
		{ name = "main bell", shape = { -2850, 45, -2737.5, 78, -2600, 135.8, -2600, 284.3, -2737.5, 342, -2850, 375 }, color = { 0.5, 0.52, 0.5 }, role = "engine", mirror = true },
	},
}
