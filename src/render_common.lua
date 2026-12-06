-- What the render files share: the palette, and the current zoom's screen
-- pixel in world units (set each frame by Render.world) for outlines that
-- stay visible zoomed out.
local max = math.max
local Common = { screenPx = 1 }

Common.COLORS = {
	space = { 0.02, 0.035, 0.06 },
	edge = { 0.4, 0.9, 1.0, 0.35 },
	gun = { 1.0, 0.92, 0.55 },
	artillery = { 1.0, 0.6, 0.25 },
	missile = { 1.0, 0.95, 0.9 },
	laser = { 0.6, 1.0, 1.0 },
	ammo = { 1.0, 0.78, 0.25 },
	salvage = { 0.45, 0.95, 0.85 },
	container = { 0.95, 0.55, 0.2 },
}

-- Outlines are drawn in world units, so they'd thin to nothing zoomed out.
-- outline(w) keeps a line at least about w * 0.7 screen pixels wide.
function Common.outline(w)
	return max(w, w * 0.7 * Common.screenPx)
end

return Common
