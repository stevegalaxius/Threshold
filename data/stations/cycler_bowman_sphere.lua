-- Bowman's bulk carrier: one enormous pressure sphere shoved along by a broad
-- engine skirt, with its berths clamped round the sphere and the crew ring on top.
-- +x is the way it flies. Parts with role = "engine" are main bells (they burn
-- aft), role = "retro" braking ones (they burn ahead). Open and edit in the Shipyard (F2).
station {
	id = "cycler_bowman_sphere", name = "Bowman sphere",
	role = "shipyard",
	color = { 0.5, 0.6, 0.6 },
	turrets = {
		{ module = "gun_m_base", turn = 120, x = -1758, y = -850 },
		{ module = "gun_m_base", turn = 120, x = 1736, y = 59 },
		{ module = "gun_m_base", turn = 120, x = -337, y = 506 },
		{ module = "gun_m_base", turn = 120, x = -26, y = -569 },
		{ module = "gun_m_base", turn = 120, x = -1400, y = 887 },
	},
	services = { "market", "shipyard", "hangar", "repair" },
	rotors = {
		hab = { over = true, spin = 0.1, x = 650, y = 0 },
	},
	berths = {
		{ heading = 28, size = 200, x = 1669.8, y = 542.2 },
		{ heading = 332, size = 200, x = 1669.8, y = -542.2 },
		{ heading = 46.4, size = 200, x = 1446.5, y = 836.4 },
		{ heading = 313.6, size = 200, x = 1446.5, y = -836.4 },
		{ heading = 64.8, size = 200, x = 1141.8, y = 1045.1 },
		{ heading = 295.2, size = 200, x = 1141.8, y = -1045.1 },
		{ heading = 83.2, size = 200, x = 786.8, y = 1146.9 },
		{ heading = 276.8, size = 200, x = 786.8, y = -1146.9 },
		{ heading = 101.6, size = 200, x = 417.8, y = 1131.4 },
		{ heading = 258.4, size = 200, x = 417.8, y = -1131.4 },
		{ heading = 120, size = 200, x = 72.5, y = 1000.3 },
		{ heading = 240, size = 200, x = 72.5, y = -1000.3 },
	},
	parts = {
		{ name = "neck", shape = { -900, -330, -100, -210, 0, -210, 0, 210, -100, 210, -900, 330 }, shade = 0.8 },
		{ name = "feed pipe -110", shape = { -900, -124, -60, -124, -60, -96, -900, -96 }, shade = 0.8, color = { 0.4, 0.66, 0.68 }, layer = "detail", collide = false },
		{ name = "feed pipe 0", shape = { -900, -14, -60, -14, -60, 14, -900, 14 }, shade = 0.8, color = { 0.95, 0.72, 0.2 }, layer = "detail", collide = false },
		{ name = "feed pipe 110", shape = { -900, 96, -60, 96, -60, 124, -900, 124 }, shade = 0.8, color = { 0.4, 0.66, 0.68 }, layer = "detail", collide = false },
		{ name = "sphere", shape = { 1548.1, 58.9, 1532.7, 175.6, 1502.2, 289.3, 1457.2, 398.1, 1398.3, 500, 1326.7, 593.4, 1243.4, 676.7, 1150, 748.3, 1048.1, 807.2, 939.3, 852.2, 825.6, 882.7, 708.9, 898.1, 591.1, 898.1, 474.4, 882.7, 360.7, 852.2, 251.9, 807.2, 150, 748.3, 56.6, 676.7, -26.7, 593.4, -98.3, 500, -157.2, 398.1, -202.2, 289.3, -232.7, 175.6, -248.1, 58.9, -248.1, -58.9, -232.7, -175.6, -202.2, -289.3, -157.2, -398.1, -98.3, -500, -26.7, -593.4, 56.6, -676.7, 150, -748.3, 251.9, -807.2, 360.7, -852.2, 474.4, -882.7, 591.1, -898.1, 708.9, -898.1, 825.6, -882.7, 939.3, -852.2, 1048.1, -807.2, 1150, -748.3, 1243.4, -676.7, 1326.7, -593.4, 1398.3, -500, 1457.2, -398.1, 1502.2, -289.3, 1532.7, -175.6, 1548.1, -58.9 }, shade = 0.8, color = { 0.8, 0.84, 0.82 } },
		{ name = "sphere meridian", shape = { -240, -22, 1540, -22, 1540, 22, -240, 22 }, color = { 0.2, 0.6, 0.6 }, layer = "detail", collide = false },
		{ name = "sphere girth", shape = { 628, -890, 672, -890, 672, 890, 628, 890 }, shade = 0.85, color = { 0.2, 0.6, 0.6 }, layer = "detail", collide = false },
		{ name = "clamp 0", shape = { 1438, -521.6, 1467.4, -474.3, 1493.9, -425.3, 1517.4, -374.9, 1538, -323.2, 1453.4, -292.4, 1434.8, -339.2, 1413.5, -384.8, 1389.5, -429.1, 1363, -471.9 }, mirror = true, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 1453.7, y = -405.1 },
		} },
		{ name = "clamp 1", shape = { 1294.5, -691.1, 1334.1, -652, 1371.3, -610.6, 1405.9, -567.1, 1438, -521.6, 1363, -471.9, 1334, -513.1, 1302.6, -552.4, 1268.9, -589.9, 1233.1, -625.3 }, shade = 0.9, mirror = true, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 1336.9, y = -581.5 },
		} },
		{ name = "clamp 2", shape = { 1115.3, -822.5, 1163, -793.7, 1208.8, -762.1, 1252.7, -727.9, 1294.5, -691.1, 1233.1, -625.3, 1195.3, -658.6, 1155.6, -689.5, 1114.1, -718.1, 1071, -744.2 }, mirror = true, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 1182.2, y = -725.8 },
		} },
		{ name = "clamp 3", shape = { 910.5, -908.4, 963.5, -891.5, 1015.4, -871.5, 1066.1, -848.5, 1115.3, -822.5, 1071, -744.2, 1026.5, -767.6, 980.6, -788.5, 933.6, -806.6, 885.7, -821.9 }, shade = 0.9, mirror = true, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 998, y = -830 },
		} },
		{ name = "clamp 4", shape = { 691.2, -944.1, 746.7, -940, 801.9, -932.7, 856.5, -922.2, 910.5, -908.4, 885.7, -821.9, 836.9, -834.3, 787.4, -843.9, 737.5, -850.5, 687.3, -854.2 }, mirror = true, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 794.7, y = -888.3 },
		} },
		{ name = "clamp 5", shape = { 469.7, -927.6, 524.6, -936.6, 580, -942.4, 635.6, -944.9, 691.2, -944.1, 687.3, -854.2, 636.9, -854.9, 586.6, -852.6, 536.6, -847.4, 486.9, -839.3 }, shade = 0.9, mirror = true, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 583.3, y = -897.5 },
		} },
		{ name = "clamp 6", shape = { 258.1, -859.9, 309.4, -881.5, 361.9, -900, 415.4, -915.4, 469.7, -927.6, 486.9, -839.3, 437.7, -828.2, 389.3, -814.3, 341.9, -797.5, 295.4, -778 }, mirror = true, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 375.6, y = -857.2 },
		} },
		{ name = "clamp 7", shape = { 68.2, -744.7, 113, -777.6, 159.8, -807.9, 208.2, -835.4, 258.1, -859.9, 295.4, -778, 250.2, -755.8, 206.4, -730.9, 164.2, -703.6, 123.6, -673.7 }, shade = 0.9, mirror = true, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 183.1, y = -769.4 },
		} },
		{ name = "clamp foot 0", shape = { 1370.2, -589.4, 1426, -631.7, 1467.1, -577.5, 1411.3, -535.2 }, shade = 0.75, color = { 0.95, 0.72, 0.2 }, mirror = true, lights = {
			{ color = { 0.95, 0.72, 0.2 }, kind = "strobe", rate = 0.5, phase = 0, size = 9, x = 1434.6, y = -595.5 },
		} },
		{ name = "clamp foot 1", shape = { 1147.4, -786.6, 1186.9, -844.3, 1243, -805.9, 1203.5, -748.1 }, shade = 0.75, color = { 0.95, 0.72, 0.2 }, mirror = true, lights = {
			{ color = { 0.95, 0.72, 0.2 }, kind = "strobe", rate = 0.5, phase = 0.2, size = 9, x = 1206.5, y = -812.7 },
		} },
		{ name = "clamp foot 2", shape = { 873.7, -903.3, 893, -970.6, 958.3, -951.9, 939, -884.6 }, shade = 0.75, color = { 0.95, 0.72, 0.2 }, mirror = true, lights = {
			{ color = { 0.95, 0.72, 0.2 }, kind = "strobe", rate = 0.5, phase = 0.4, size = 9, x = 921.5, y = -946.8 },
		} },
		{ name = "clamp foot 3", shape = { 577.1, -927.8, 574.2, -997.7, 642.1, -1000.5, 645, -930.6 }, shade = 0.75, color = { 0.95, 0.72, 0.2 }, mirror = true, lights = {
			{ color = { 0.95, 0.72, 0.2 }, kind = "strobe", rate = 0.5, phase = 0.6, size = 9, x = 608.8, y = -984.1 },
		} },
		{ name = "clamp foot 4", shape = { 288, -857.3, 263.1, -922.8, 326.7, -946.9, 351.5, -881.5 }, shade = 0.75, color = { 0.95, 0.72, 0.2 }, mirror = true, lights = {
			{ color = { 0.95, 0.72, 0.2 }, kind = "strobe", rate = 0.5, phase = 0.8, size = 9, x = 300.2, y = -920.8 },
		} },
		{ name = "hab spoke 1", shape = { 725, 26, 1073.2, 227, 1058.2, 253, 710, 52 }, shade = 0.82, rotor = "hab" },
		{ name = "hab spoke 2", shape = { 665, 78, 665, 480, 635, 480, 635, 78 }, shade = 0.82, rotor = "hab" },
		{ name = "hab spoke 3", shape = { 590, 52, 241.8, 253, 226.8, 227, 575, 26 }, shade = 0.82, rotor = "hab" },
		{ name = "hab spoke 4", shape = { 575, -26, 226.8, -227, 241.8, -253, 590, -52 }, shade = 0.82, rotor = "hab" },
		{ name = "hab spoke 5", shape = { 635, -78, 635, -480, 665, -480, 665, -78 }, shade = 0.82, rotor = "hab" },
		{ name = "hab spoke 6", shape = { 710, -52, 1058.2, -253, 1073.2, -227, 725, -26 }, shade = 0.82, rotor = "hab" },
		{ name = "hab ring 1", shape = { 1220, 0, 1215.1, 74.4, 1200.6, 147.5, 1176.6, 218.1, 1084.2, 179.9, 1104, 121.6, 1116, 61.3, 1120, 0 }, shade = 1.1, rotor = "hab", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1192.8, y = 35.6 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1183.5, y = 106.1 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1165.1, y = 174.9 },
		} },
		{ name = "hab ring 2", shape = { 1176.6, 218.1, 1143.6, 285, 1102.2, 347, 1053.1, 403.1, 982.3, 332.3, 1022.9, 286.1, 1057, 235, 1084.2, 179.9 }, rotor = "hab", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1137.9, y = 240.6 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1102.3, y = 302.2 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1059, y = 358.7 },
		} },
		{ name = "hab ring 3", shape = { 1053.1, 403.1, 997, 452.2, 935, 493.6, 868.1, 526.6, 829.9, 434.2, 885, 407, 936.1, 372.9, 982.3, 332.3 }, shade = 1.1, rotor = "hab", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1008.7, y = 409 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 952.2, y = 452.3 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 890.6, y = 487.9 },
		} },
		{ name = "hab ring 4", shape = { 868.1, 526.6, 797.5, 550.6, 724.4, 565.1, 650, 570, 650, 470, 711.3, 466, 771.6, 454, 829.9, 434.2 }, rotor = "hab", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 824.9, y = 515.1 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 756.1, y = 533.5 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 685.6, y = 542.8 },
		} },
		{ name = "hab ring 5", shape = { 650, 570, 575.6, 565.1, 502.5, 550.6, 431.9, 526.6, 470.1, 434.2, 528.4, 454, 588.7, 466, 650, 470 }, shade = 1.1, rotor = "hab", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 614.4, y = 542.8 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 543.9, y = 533.5 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 475.1, y = 515.1 },
		} },
		{ name = "hab ring 6", shape = { 431.9, 526.6, 365, 493.6, 303, 452.2, 246.9, 403.1, 317.7, 332.3, 363.9, 372.9, 415, 407, 470.1, 434.2 }, rotor = "hab", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 409.4, y = 487.9 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 347.8, y = 452.3 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 291.3, y = 409 },
		} },
		{ name = "hab ring 7", shape = { 246.9, 403.1, 197.8, 347, 156.4, 285, 123.4, 218.1, 215.8, 179.9, 243, 235, 277.1, 286.1, 317.7, 332.3 }, shade = 1.1, rotor = "hab", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 241, y = 358.7 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 197.7, y = 302.2 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 162.1, y = 240.6 },
		} },
		{ name = "hab ring 8", shape = { 123.4, 218.1, 99.4, 147.5, 84.9, 74.4, 80, 0, 180, 0, 184, 61.3, 196, 121.6, 215.8, 179.9 }, rotor = "hab", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 134.9, y = 174.9 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 116.5, y = 106.1 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 107.2, y = 35.6 },
		} },
		{ name = "hab ring 9", shape = { 80, 0, 84.9, -74.4, 99.4, -147.5, 123.4, -218.1, 215.8, -179.9, 196, -121.6, 184, -61.3, 180, 0 }, shade = 1.1, rotor = "hab", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 107.2, y = -35.6 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 116.5, y = -106.1 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 134.9, y = -174.9 },
		} },
		{ name = "hab ring 10", shape = { 123.4, -218.1, 156.4, -285, 197.8, -347, 246.9, -403.1, 317.7, -332.3, 277.1, -286.1, 243, -235, 215.8, -179.9 }, rotor = "hab", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 162.1, y = -240.6 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 197.7, y = -302.2 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 241, y = -358.7 },
		} },
		{ name = "hab ring 11", shape = { 246.9, -403.1, 303, -452.2, 365, -493.6, 431.9, -526.6, 470.1, -434.2, 415, -407, 363.9, -372.9, 317.7, -332.3 }, shade = 1.1, rotor = "hab", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 291.3, y = -409 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 347.8, y = -452.3 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 409.4, y = -487.9 },
		} },
		{ name = "hab ring 12", shape = { 431.9, -526.6, 502.5, -550.6, 575.6, -565.1, 650, -570, 650, -470, 588.7, -466, 528.4, -454, 470.1, -434.2 }, rotor = "hab", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 475.1, y = -515.1 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 543.9, y = -533.5 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 614.4, y = -542.8 },
		} },
		{ name = "hab ring 13", shape = { 650, -570, 724.4, -565.1, 797.5, -550.6, 868.1, -526.6, 829.9, -434.2, 771.6, -454, 711.3, -466, 650, -470 }, shade = 1.1, rotor = "hab", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 685.6, y = -542.8 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 756.1, y = -533.5 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 824.9, y = -515.1 },
		} },
		{ name = "hab ring 14", shape = { 868.1, -526.6, 935, -493.6, 997, -452.2, 1053.1, -403.1, 982.3, -332.3, 936.1, -372.9, 885, -407, 829.9, -434.2 }, rotor = "hab", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 890.6, y = -487.9 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 952.2, y = -452.3 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1008.7, y = -409 },
		} },
		{ name = "hab ring 15", shape = { 1053.1, -403.1, 1102.2, -347, 1143.6, -285, 1176.6, -218.1, 1084.2, -179.9, 1057, -235, 1022.9, -286.1, 982.3, -332.3 }, shade = 1.1, rotor = "hab", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1059, y = -358.7 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1102.3, y = -302.2 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1137.9, y = -240.6 },
		} },
		{ name = "hab ring 16", shape = { 1176.6, -218.1, 1200.6, -147.5, 1215.1, -74.4, 1220, 0, 1120, 0, 1116, -61.3, 1104, -121.6, 1084.2, -179.9 }, rotor = "hab", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1165.1, y = -174.9 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1183.5, y = -106.1 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 1192.8, y = -35.6 },
		} },
		{ name = "hab hub", shape = { 775.6, 33.6, 741.9, 91.9, 683.6, 125.6, 616.4, 125.6, 558.1, 91.9, 524.4, 33.6, 524.4, -33.6, 558.1, -91.9, 616.4, -125.6, 683.6, -125.6, 741.9, -91.9, 775.6, -33.6 }, shade = 1.15, rotor = "hab", lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 650, y = -65 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 8, x = 650, y = 65 },
		} },
		{ name = "bow cab", shape = { 1510, -170, 1670, -140, 1760, -60, 1760, 60, 1670, 140, 1510, 170 }, shade = 1.1, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 10, x = 1720, y = -45 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 10, x = 1720, y = 0 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 10, x = 1720, y = 45 },
			{ kind = "strobe", rate = 0.8, phase = 0, size = 22, x = 1590, y = 0 },
		} },
		{ name = "braking bottle", shape = { 1510, -270, 1610, -270, 1640, -240, 1640, -210, 1610, -180, 1510, -180, 1480, -210, 1480, -240 }, shade = 0.75, color = { 0.8, 0.84, 0.82 }, mirror = true, lights = {
			{ kind = "nav", size = 24, x = 1550, y = -260 },
		} },
		{ name = "braking bell", shape = { 1698, -261, 1640.4, -243, 1640.4, -207, 1698, -189 }, color = { 0.46, 0.48, 0.52 }, role = "retro", mirror = true },
		{ name = "dock", shape = { -350, 254, -350, 526, -364, 540, -596, 540, -610, 526, -610, 254, -596, 240, -364, 240 }, shade = 0.9, dock = true, dockHeading = 90, lights = {
			{ color = { 0.4, 1, 0.5 }, kind = "strobe", rate = 0.7, size = 8, x = -368, y = 526 },
			{ color = { 0.4, 1, 0.5 }, kind = "strobe", rate = 0.7, size = 8, x = -592, y = 526 },
		} },
		{ name = "pump house", shape = { -596, -480, -364, -480, -340, -456, -340, -264, -364, -240, -596, -240, -620, -264, -620, -456 }, shade = 0.95, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -560, y = -370 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -510, y = -370 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -460, y = -370 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -410, y = -370 },
		} },
		{ name = "skirt", shape = { -880, -420, -1080, -820, -1420, -900, -1420, 900, -1080, 820, -880, 420 }, shade = 0.85, lights = {
			{ kind = "nav", size = 24, x = -1300, y = -860 },
			{ kind = "nav", size = 24, x = -1300, y = 860 },
		} },
		{ name = "skirt rib", shape = { -1360, -840, -1320, -840, -1320, 840, -1360, 840 }, shade = 0.8, color = { 0.95, 0.72, 0.2 }, layer = "detail", collide = false },
		{ name = "heat exchanger 210", shape = { -1270, -340, -1090, -340, -1090, -80, -1270, -80 }, shade = 0.55, layer = "detail", mirror = true, collide = false },
		{ name = "heat exchanger 560", shape = { -1270, -690, -1090, -690, -1090, -430, -1270, -430 }, shade = 0.55, layer = "detail", mirror = true, collide = false },
		{ name = "main bell collar", shape = { -1633.2, -114, -1480, -114, -1480, 114, -1633.2, 114 }, color = { 0.46, 0.48, 0.52 } },
		{ name = "main bell", shape = { -1900, -190, -1769.5, -152, -1610, -85.5, -1610, 85.5, -1769.5, 152, -1900, 190 }, color = { 0.5, 0.52, 0.5 }, role = "engine" },
		{ name = "side bell collar", shape = { -1646.6, -486, -1498, -486, -1498, -294, -1646.6, -294 }, color = { 0.46, 0.48, 0.52 }, mirror = true },
		{ name = "side bell", shape = { -1860, -550, -1755.6, -518, -1628, -462, -1628, -318, -1755.6, -262, -1860, -230 }, color = { 0.5, 0.52, 0.5 }, role = "engine", mirror = true },
		{ name = "outer bell collar", shape = { -1613.3, -810, -1468.8, -810, -1468.8, -660, -1613.3, -660 }, color = { 0.46, 0.48, 0.52 }, mirror = true },
		{ name = "outer bell", shape = { -1780, -860, -1698.4, -835, -1598.8, -791.3, -1598.8, -678.8, -1698.4, -635, -1780, -610 }, color = { 0.5, 0.52, 0.5 }, role = "engine", mirror = true },
	},
}
