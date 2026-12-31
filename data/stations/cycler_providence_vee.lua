-- Providence's cycler: two armoured wings in a V, shut at the bow. Ships dock along
-- the wings' inner faces; the hangar in the bow opens aft into the V.
-- +x is the way it flies. Parts with role = "engine" are main bells (they burn
-- aft), role = "retro" braking ones (they burn ahead). Open and edit in the Shipyard (F2).
station {
	id = "cycler_providence_vee", name = "Providence armoured V",
	role = "shipyard",
	color = { 0.56, 0.62, 0.72 },
	turrets = {
		{ module = "gun_m_base", turn = 120, x = -1786, y = -1400 },
		{ module = "gun_m_base", turn = 120, x = 2040, y = 0 },
		{ module = "gun_m_base", turn = 120, x = 188, y = -748 },
		{ module = "gun_m_base", turn = 120, x = 551, y = 555 },
		{ module = "gun_m_base", turn = 120, x = 1089, y = -341 },
		{ module = "gun_m_base", turn = 120, x = -576, y = -1049 },
	},
	services = { "market", "shipyard", "hangar", "repair" },
	rotors = {
	},
	hangar = { h = 28, w = 19 },
	berths = {
		{ heading = 110.9, size = 200, x = -1374.6, y = -812.1 },
		{ heading = 110.9, size = 200, x = -1155.1, y = -728.2 },
		{ heading = 110.9, size = 200, x = -935.6, y = -644.3 },
		{ heading = 110.9, size = 200, x = -716.1, y = -560.3 },
		{ heading = 110.9, size = 200, x = -496.6, y = -476.4 },
		{ heading = 110.9, size = 200, x = -277.1, y = -392.5 },
		{ heading = 110.9, size = 200, x = -57.6, y = -308.5 },
		{ heading = 249.1, size = 200, x = -1374.6, y = 812.1 },
		{ heading = 249.1, size = 200, x = -1155.1, y = 728.2 },
		{ heading = 249.1, size = 200, x = -935.6, y = 644.3 },
		{ heading = 249.1, size = 200, x = -716.1, y = 560.3 },
		{ heading = 249.1, size = 200, x = -496.6, y = 476.4 },
		{ heading = 249.1, size = 200, x = -277.1, y = 392.5 },
		{ heading = 249.1, size = 200, x = -57.6, y = 308.5 },
	},
	parts = {
		{ name = "bow", shape = { 2063.8, 0, 567.8, -572, 567.8, 572 }, shade = 0.92, color = { 0.56, 0.62, 0.72 } },
		{ name = "wing", shape = { 608.6, -550, -1438.2, -1339, -1438.2, -1075, 608.6, -292.4 }, shade = 0.95, color = { 0.4, 0.45, 0.54 }, mirror = true },
		{ name = "plate 1", shape = { 1982.2, -39.2, 975.8, -472, 975.8, -296, 1982.2, -7.2 }, shade = 1.02, color = { 0.66, 0.72, 0.8 }, mirror = true },
		{ name = "plate line 1", shape = { 1825.8, -67, 1023.4, -373.8, 1023.4, -351.4, 1825.8, -44.6 }, color = { 0.3, 0.55, 0.95 }, layer = "detail", mirror = true, collide = false },
		{ name = "plate 2", shape = { 975.8, -472, 193.8, -771, 193.8, -595, 975.8, -296 }, shade = 1.02, color = { 0.66, 0.72, 0.8 }, mirror = true },
		{ name = "plate line 2", shape = { 819.4, -451.8, 241.4, -672.8, 241.4, -650.4, 819.4, -429.4 }, color = { 0.3, 0.55, 0.95 }, layer = "detail", mirror = true, collide = false },
		{ name = "plate 3", shape = { 193.8, -771, -588.2, -1070, -588.2, -894, 193.8, -595 }, shade = 1.02, color = { 0.66, 0.72, 0.8 }, mirror = true },
		{ name = "plate line 3", shape = { 37.4, -750.8, -540.6, -971.8, -540.6, -949.4, 37.4, -728.4 }, color = { 0.3, 0.55, 0.95 }, layer = "detail", mirror = true, collide = false },
		{ name = "plate 4", shape = { -588.2, -1070, -1404.2, -1382, -1404.2, -1206, -588.2, -894 }, shade = 1.02, color = { 0.66, 0.72, 0.8 }, mirror = true },
		{ name = "plate line 4", shape = { -744.6, -1049.8, -1356.6, -1283.8, -1356.6, -1261.4, -744.6, -1027.4 }, color = { 0.3, 0.55, 0.95 }, layer = "detail", mirror = true, collide = false },
		{ name = "hangar walls", shape = { 1143.1, 232, 570.5, 232, 554.2, 212.8, 554.2, -212.8, 570.5, -232, 1143.1, -232, 1159.4, -212.8, 1159.4, 212.8 }, shade = 0.95, color = { 0.66, 0.72, 0.8 } },
		{ name = "hangar roof", shape = { 1125.4, 192, 574.6, 192, 574.6, -192, 1125.4, -192 }, color = { 0.14, 0.16, 0.2 }, layer = "detail", collide = false },
		{ name = "hangar rib 0", shape = { 1126.8, 192, 1110.4, 192, 1110.4, -192, 1126.8, -192 }, color = { 0.4, 0.46, 0.56 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7.2, x = 1118.6, y = -172.8 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7.2, x = 1118.6, y = 172.8 },
		} },
		{ name = "hangar rib 1", shape = { 1020.7, 192, 1004.4, 192, 1004.4, -192, 1020.7, -192 }, color = { 0.4, 0.46, 0.56 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7.2, x = 1012.5, y = -172.8 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7.2, x = 1012.5, y = 172.8 },
		} },
		{ name = "hangar rib 2", shape = { 914.6, 192, 898.3, 192, 898.3, -192, 914.6, -192 }, color = { 0.4, 0.46, 0.56 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7.2, x = 906.4, y = -172.8 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7.2, x = 906.4, y = 172.8 },
		} },
		{ name = "hangar rib 3", shape = { 808.5, 192, 792.2, 192, 792.2, -192, 808.5, -192 }, color = { 0.4, 0.46, 0.56 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7.2, x = 800.4, y = -172.8 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7.2, x = 800.4, y = 172.8 },
		} },
		{ name = "hangar rib 4", shape = { 702.4, 192, 686.1, 192, 686.1, -192, 702.4, -192 }, color = { 0.4, 0.46, 0.56 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7.2, x = 694.3, y = -172.8 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7.2, x = 694.3, y = 172.8 },
		} },
		{ name = "hangar rib 5", shape = { 596.4, 192, 580, 192, 580, -192, 596.4, -192 }, color = { 0.4, 0.46, 0.56 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7.2, x = 588.2, y = -172.8 },
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 7.2, x = 588.2, y = 172.8 },
		} },
		{ name = "hangar centre line", shape = { 1098.2, 4.8, 595, 4.8, 595, -4.8, 1098.2, -4.8 }, color = { 0.3, 0.55, 0.95 }, layer = "detail", collide = false },
		{ name = "hangar door", shape = { 571.9, 144, 461.7, 144, 452.2, 132.8, 452.2, -132.8, 461.7, -144, 571.9, -144, 581.4, -132.8, 581.4, 132.8 }, shade = 0.8, color = { 0.66, 0.72, 0.8 }, dock = true, dockHeading = 180, lights = {
			{ color = { 0.4, 1, 0.5 }, kind = "strobe", rate = 0.7, size = 9.6, x = 461.7, y = 129.6 },
			{ color = { 0.4, 1, 0.5 }, kind = "strobe", rate = 0.7, size = 9.6, x = 461.7, y = -129.6 },
		} },
		{ name = "tower foot", shape = { 1297.1, -78, 1436.5, -78, 1463.7, -46, 1463.7, 46, 1436.5, 78, 1297.1, 78, 1269.9, 46, 1269.9, -46 }, shade = 1.05, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false },
		{ name = "tower", shape = { 1310.7, -198, 1387.2, -198, 1422.9, -36, 1422.9, 36, 1387.2, 198, 1310.7, 198 }, shade = 1.08, color = { 0.66, 0.72, 0.8 }, layer = "detail", collide = false, lights = {
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 10.4, x = 1382.1, y = -144 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 10.4, x = 1400, y = -72 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 10.4, x = 1407.6, y = 0 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 10.4, x = 1400, y = 72 },
			{ color = { 0.75, 0.9, 1 }, kind = "window", size = 10.4, x = 1382.1, y = 144 },
		} },
		{ name = "engine block", shape = { -1533.4, -1411, -1417.8, -1411, -1383.8, -1371, -1383.8, -1075, -1417.8, -1035, -1533.4, -1035, -1567.4, -1075, -1567.4, -1371 }, shade = 0.95, color = { 0.56, 0.62, 0.72 }, mirror = true, lights = {
			{ kind = "nav", size = 19.2, x = -1472.2, y = -1355 },
		} },
		{ name = "main collar", shape = { -1649, -1375, -1547, -1375, -1547, -1255, -1649, -1255 }, color = { 0.46, 0.48, 0.52 }, mirror = true },
		{ name = "main", shape = { -1805.4, -1415, -1728.9, -1395, -1635.4, -1360, -1635.4, -1270, -1728.9, -1235, -1805.4, -1215 }, color = { 0.46, 0.48, 0.52 }, role = "engine", mirror = true },
		{ name = "side collar", shape = { -1645.7, -1163.8, -1547, -1163.8, -1547, -1082.2, -1645.7, -1082.2 }, color = { 0.46, 0.48, 0.52 }, mirror = true },
		{ name = "side", shape = { -1764.6, -1191, -1706.5, -1177.4, -1635.4, -1153.6, -1635.4, -1092.4, -1706.5, -1068.6, -1764.6, -1055 }, color = { 0.46, 0.48, 0.52 }, role = "engine", mirror = true },
		{ name = "braking pod", shape = { 1111.8, -476, 1213.8, -476, 1213.8, -348, 1111.8, -348 }, color = { 0.4, 0.45, 0.54 }, mirror = true },
		{ name = "braking bell", shape = { 1254.6, -471.2, 1215.4, -456.8, 1215.4, -428, 1254.6, -413.6 }, color = { 0.46, 0.48, 0.52 }, role = "retro", mirror = true },
		{ name = "berth 1 foot", shape = { -1203.7, -1007, -1218, -969.6, -1386.1, -1033.9, -1371.8, -1071.2 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -1294.9, y = -1020.4 },
		} },
		{ name = "berth 1 arm 1", shape = { -1200, -969.1, -1242.1, -858.9, -1266.4, -868.2, -1224.3, -978.4 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false },
		{ name = "berth 1 arm 2", shape = { -1375.6, -1036.3, -1417.7, -926, -1442, -935.3, -1399.9, -1045.6 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false },
		{ name = "berth 2 foot", shape = { -984.2, -923, -998.5, -885.6, -1166.6, -949.9, -1152.4, -987.3 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -1075.4, y = -936.4 },
		} },
		{ name = "berth 2 arm 1", shape = { -980.5, -885.2, -1022.6, -774.9, -1046.9, -784.2, -1004.8, -894.4 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false },
		{ name = "berth 2 arm 2", shape = { -1156.1, -952.3, -1198.2, -842.1, -1222.5, -851.4, -1180.4, -961.6 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false },
		{ name = "berth 3 foot", shape = { -764.7, -839.1, -779, -801.7, -947.1, -866, -932.8, -903.4 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -855.9, y = -852.5 },
		} },
		{ name = "berth 3 arm 1", shape = { -761, -801.3, -803.1, -691, -827.4, -700.3, -785.3, -810.5 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false },
		{ name = "berth 3 arm 2", shape = { -936.6, -868.4, -978.7, -758.2, -1003, -767.5, -960.9, -877.7 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false },
		{ name = "berth 4 foot", shape = { -545.2, -755.1, -559.5, -717.8, -727.6, -782.1, -713.3, -819.4 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -636.4, y = -768.6 },
		} },
		{ name = "berth 4 arm 1", shape = { -541.5, -717.3, -583.6, -607.1, -607.9, -616.4, -565.8, -726.6 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false },
		{ name = "berth 4 arm 2", shape = { -717.1, -784.4, -759.2, -674.2, -783.5, -683.5, -741.4, -793.7 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false },
		{ name = "berth 5 foot", shape = { -325.7, -671.2, -340, -633.9, -508.1, -698.1, -493.8, -735.5 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -416.9, y = -684.7 },
		} },
		{ name = "berth 5 arm 1", shape = { -322, -633.4, -364.1, -523.2, -388.4, -532.5, -346.3, -642.7 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false },
		{ name = "berth 5 arm 2", shape = { -497.6, -700.5, -539.7, -590.3, -564, -599.6, -521.9, -709.8 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false },
		{ name = "berth 6 foot", shape = { -106.2, -587.3, -120.5, -549.9, -288.6, -614.2, -274.3, -651.6 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -197.4, y = -600.8 },
		} },
		{ name = "berth 6 arm 1", shape = { -102.5, -549.5, -144.6, -439.2, -168.9, -448.5, -126.8, -558.8 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false },
		{ name = "berth 6 arm 2", shape = { -278.1, -616.6, -320.2, -506.4, -344.5, -515.7, -302.4, -625.9 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false },
		{ name = "berth 7 foot", shape = { 113.3, -503.4, 99, -466, -69.1, -530.3, -54.8, -567.6 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 22.1, y = -516.8 },
		} },
		{ name = "berth 7 arm 1", shape = { 117, -465.5, 74.9, -355.3, 50.6, -364.6, 92.7, -474.8 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false },
		{ name = "berth 7 arm 2", shape = { -58.6, -532.7, -100.7, -422.4, -125, -431.7, -82.9, -542 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false },
		{ name = "berth 8 foot", shape = { -1371.8, 1071.2, -1386.1, 1033.9, -1218, 969.6, -1203.7, 1007 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -1294.9, y = 1020.4 },
		} },
		{ name = "berth 8 arm 1", shape = { -1399.9, 1045.6, -1442, 935.3, -1417.7, 926, -1375.6, 1036.3 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false },
		{ name = "berth 8 arm 2", shape = { -1224.3, 978.4, -1266.4, 868.2, -1242.1, 858.9, -1200, 969.1 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false },
		{ name = "berth 9 foot", shape = { -1152.4, 987.3, -1166.6, 949.9, -998.5, 885.6, -984.2, 923 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -1075.4, y = 936.4 },
		} },
		{ name = "berth 9 arm 1", shape = { -1180.4, 961.6, -1222.5, 851.4, -1198.2, 842.1, -1156.1, 952.3 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false },
		{ name = "berth 9 arm 2", shape = { -1004.8, 894.4, -1046.9, 784.2, -1022.6, 774.9, -980.5, 885.2 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false },
		{ name = "berth 10 foot", shape = { -932.8, 903.4, -947.1, 866, -779, 801.7, -764.7, 839.1 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -855.9, y = 852.5 },
		} },
		{ name = "berth 10 arm 1", shape = { -960.9, 877.7, -1003, 767.5, -978.7, 758.2, -936.6, 868.4 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false },
		{ name = "berth 10 arm 2", shape = { -785.3, 810.5, -827.4, 700.3, -803.1, 691, -761, 801.3 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false },
		{ name = "berth 11 foot", shape = { -713.3, 819.4, -727.6, 782.1, -559.5, 717.8, -545.2, 755.1 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -636.4, y = 768.6 },
		} },
		{ name = "berth 11 arm 1", shape = { -741.4, 793.7, -783.5, 683.5, -759.2, 674.2, -717.1, 784.4 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false },
		{ name = "berth 11 arm 2", shape = { -565.8, 726.6, -607.9, 616.4, -583.6, 607.1, -541.5, 717.3 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false },
		{ name = "berth 12 foot", shape = { -493.8, 735.5, -508.1, 698.1, -340, 633.9, -325.7, 671.2 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -416.9, y = 684.7 },
		} },
		{ name = "berth 12 arm 1", shape = { -521.9, 709.8, -564, 599.6, -539.7, 590.3, -497.6, 700.5 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false },
		{ name = "berth 12 arm 2", shape = { -346.3, 642.7, -388.4, 532.5, -364.1, 523.2, -322, 633.4 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false },
		{ name = "berth 13 foot", shape = { -274.3, 651.6, -288.6, 614.2, -120.5, 549.9, -106.2, 587.3 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = -197.4, y = 600.8 },
		} },
		{ name = "berth 13 arm 1", shape = { -302.4, 625.9, -344.5, 515.7, -320.2, 506.4, -278.1, 616.6 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false },
		{ name = "berth 13 arm 2", shape = { -126.8, 558.8, -168.9, 448.5, -144.6, 439.2, -102.5, 549.5 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false },
		{ name = "berth 14 foot", shape = { -54.8, 567.6, -69.1, 530.3, 99, 466, 113.3, 503.4 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false, lights = {
			{ color = { 1, 0.85, 0.55 }, kind = "window", size = 9, x = 22.1, y = 516.8 },
		} },
		{ name = "berth 14 arm 1", shape = { -82.9, 542, -125, 431.7, -100.7, 422.4, -58.6, 532.7 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false },
		{ name = "berth 14 arm 2", shape = { 92.7, 474.8, 50.6, 364.6, 74.9, 355.3, 117, 465.5 }, color = { 0.56, 0.62, 0.72 }, layer = "detail", collide = false },
	},
}
