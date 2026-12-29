# The look: lit vector art

Ships and stations are vector art in the line of Warning Forever and Captain
Forever: flat shapes with bright outlines, so a hull reads at a glance and you
can see which part is which. The game grew past those, so the look does too:
the outlines stay, and light falls on what is inside them.

## Rules

1. **The outline is the ship.** Every hull part keeps its bright outline in its
   own colour. Light never replaces it or dims it.
2. **Dark inside, lit by the sun.** The fill stays dark, with a bevel that
   catches the light as the hull turns. Colour belongs to the lines and lamps.
3. **Ships outshine the ground.** Planets are detailed but rolled off below the
   level where things glow. Engines, shots, lamps and bright outlines glow.
4. **One sun.** `Light.SUN` lights hulls and planets from the same side.
5. **Pieces keep their materials.** Paint is matte and keeps its colour; bare
   metal is darker, grained and flares in the sun. On a ship, parts are metal
   unless marked primary or secondary; on a station, `detail` parts (masts,
   trim) are. Trim gets a thin, faint outline.
6. **Looks keep telling the truth.** Air is drawn as deep as it is to fly
   through, and a gas giant's clouds are solid from where the crush starts.
7. **Things in clouds are in them.** A gas giant fades from space to solid cloud
   with no line at the edge, and the clouds pass in front of a cloud city.

8. **Rock is faces, hulls are plates.** Rocks are cut stones: flat faces, matte
   stone, rust on iron-bearing ones; ice stays clear and flares where a face
   meets the sun. Rocks never glow, so ore still has to be looked for.

9. **Dead things look dead.** A wreck is lit like a hull, but its paint is
   burnt grey, soot lies across it and its outline is dim: it must never be
   taken for a working ship.
10. **Blasts are light, dust is not.** An explosion adds light and throws
   streaks to its edge; dust is soft grey puffs.

## Where it is

| What | File |
|---|---|
| Hull lighting, the glow, the sun's direction | `src/render_light.lua` |
| Loose rock, ice and scrap, and giant asteroids: flat faces, each lit by how it looks at the sun | `src/rock_look.lua` |
| Planets and moons: the shader, and each body's colours and numbers in `Look.looks` | `src/planet_look.lua` |
| The plain planets (setting off, or no shader) | `src/render_planets.lua` |
| Cyclers under way: engine plumes, and the hull from far off | `src/cycler_look.lua` |
| The backdrop of each place | `src/sky.lua` |

New hulls and stations are lit with no extra work: the bevel is worked out from
each part's outline. `glow` parts aren't lit. Machinery with no design file
(acceleration gates, cargo containers) is put together with `Light.build`, and a
lone polygon (the Heaven-Ladder (Mars)) is filled with `Light.shape`. Draw a hull out in the world with `Light.drawHull`; screens
(hangar, ship sheet, editor) keep the plain `HullShape.draw`.

A hull is one draw call. `Light.mesh` puts all its fills, outlines, trim and
glow into one mesh, kept for each list of parts, and the paint, line width and
zoom reach the shader as uniforms. So a list of parts has to be made once and
kept, and a part's fields left alone once it's been drawn: for a second colour
or shade, build a second hull (as cargo containers do). Drawing plate by plate
is what made Mars slow.

Settings has a switch each for Detailed planets, Lit hulls, stations and rocks, and Glow.
