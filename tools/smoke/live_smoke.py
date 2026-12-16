#!/usr/bin/env python3
"""Live smoke test on the MCP debug bridge (B-037).

Starts the game on a fresh world with --bridge (under xvfb-run when there is
no display), then drives the real game loop through the places where maps
hand ships to each other:

  1. Earth, idle
  2. out of Earth's map into Earth system space
  3. into Luna's bubble
  4. Pluto, out into its system space and into Milliways
  5. Jupiter, out into its system space and into Mahakala, an outpost
  6. Earth system space again, beside a passing cycler

After every phase, and every few seconds inside one, it checks that:
  - no A-Life ship is awake in two live maps at once (Live.maps)
  - no awake ship that is mid-trip sits still for long
  - the game is still running and the bridge answers

Usage: python3 tools/smoke/live_smoke.py [--seed N] [--port P] [--speed X]
Exit code 0 when every check passes. The game's own log is kept in
smoke.log in the temporary save folder, whose path is printed on failure.
"""
import argparse, json, os, shutil, signal, socket, subprocess, sys, tempfile, time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

# Run inside the game after every check. SMOKE (kept in package.loaded,
# since eval globals last one call) keeps where each mid-trip
# ship was last seen, so one that hasn't moved can be caught.
CHECK = r'''
local Live=require("src.live_ships")
local clock=game.universe.clock
SMOKE=package.loaded.threshold_smoke or {seen={}};package.loaded.threshold_smoke=SMOKE
local where,dup,stuck,awake={}, {}, {}, 0
for _,m in ipairs(Live.maps(game)) do
 local scene=m.scene
 for id,e in pairs(scene.alifeOnline or {}) do
  awake=awake+1
  if where[id] then dup[#dup+1]=id.." in "..where[id].." and "..tostring(scene.fieldId) end
  where[id]=tostring(scene.fieldId)
  local r=game.universe.npcs[id]
  local moving=r and (r.transit or r.state=="transit" or e.alifeEgress)
  if moving and e.body and not e.body:isDestroyed() and not e.dockState then
   local x,y=e.body:getPosition()
   local s=SMOKE.seen[id]
   if s and s.field==scene.fieldId and clock-s.clock>=STILL then
    if (x-s.x)^2+(y-s.y)^2<50^2 then stuck[#stuck+1]=id.." still for "..math.floor(clock-s.clock).."s in "..tostring(scene.fieldId) end
    s=nil
   end
   if not s then SMOKE.seen[id]={x=x,y=y,clock=clock,field=scene.fieldId} end
  else SMOKE.seen[id]=nil end
 end
end
return {field=game.fieldId,clock=clock,awake=awake,maps=#Live.maps(game),dup=dup,stuck=stuck}
'''

# Keep the player flying down a lane at a steady speed, the way it's heading.
CRUISE = r'''
local p=game.player and game.player.body
if not p or p:isDestroyed() then return end
local vx,vy=p:getLinearVelocity();local v=math.sqrt(vx*vx+vy*vy)
if v>1 then p:setLinearVelocity(vx/v*1500,vy/v*1500) end
'''

class Bridge:
    def __init__(self, port):
        self.port, self.sock, self.n, self.buf = port, None, 0, b""
    def connect(self, wait):
        end = time.time() + wait
        while time.time() < end:
            try:
                self.sock = socket.create_connection(("127.0.0.1", self.port), timeout=120)
                return
            except OSError:
                time.sleep(1)
        raise RuntimeError("the bridge never answered on port %d" % self.port)
    def call(self, cmd, **kw):
        self.n += 1
        kw.update(id=self.n, cmd=cmd)
        self.sock.sendall((json.dumps(kw) + "\n").encode())
        while b"\n" not in self.buf:
            chunk = self.sock.recv(1 << 20)
            if not chunk: raise RuntimeError("the game closed the bridge (crashed?)")
            self.buf += chunk
        line, self.buf = self.buf.split(b"\n", 1)
        reply = json.loads(line)
        if not reply.get("ok"):
            raise RuntimeError("bridge %s failed: %s" % (cmd, reply.get("error")))
        return reply.get("result")
    def eval(self, code):
        try:
            return self.call("eval", code=code).get("value")
        except RuntimeError as e:
            raise RuntimeError("%s\n  while running: %s" % (str(e).split("\nstack traceback")[0], code.strip()[:160]))

class Smoke:
    def __init__(self, bridge, game, still):
        self.b, self.game, self.failures, self.still = bridge, game, [], still
    def alive(self):
        if self.game.poll() is not None:
            raise RuntimeError("the game exited (code %s)" % self.game.returncode)
    def check(self, phase):
        self.alive()
        r = self.b.eval("STILL=%d\n" % self.still + CHECK)
        for d in (r.get("dup") or []):
            self.failures.append("%s: awake in two maps: %s" % (phase, d))
        for s in (r.get("stuck") or []):
            self.failures.append("%s: mid-trip ship sits still: %s" % (phase, s))
        return r
    def run_for(self, phase, seconds, until=None, hold=None):
        """Let the sim run `seconds` of game clock, checking as it goes.
        With `until` (Lua returning true), stop early once it holds.
        `hold` is Lua run before each check (the autopilot: no one is at
        the keys)."""
        start = self.b.eval("return game.universe.clock")
        last = None
        while True:
            time.sleep(1.5)
            if hold: self.b.eval(hold)
            last = self.check(phase)
            if until and self.b.eval(until): return True, last
            if last["clock"] - start >= seconds: return (not until), last

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--port", type=int, default=7791)
    ap.add_argument("--speed", type=float, default=4, help="T.timeScale while running")
    ap.add_argument("--still", type=int, default=20, help="game seconds a mid-trip ship may sit still")
    args = ap.parse_args()

    save = tempfile.mkdtemp(prefix="threshold-smoke-")
    env = dict(os.environ, XDG_DATA_HOME=save, APPDATA=save)
    cmd = ["love", ROOT, "--bridge", "--port", str(args.port), "--seed", str(args.seed)]
    if not os.environ.get("DISPLAY") and shutil.which("xvfb-run") and os.name != "nt":
        cmd = ["xvfb-run", "-a"] + cmd
    log = open(os.path.join(save, "smoke.log"), "w")
    # (its own process group, so xvfb-run's child LÖVE goes down with it)
    game = subprocess.Popen(cmd, stdout=log, stderr=subprocess.STDOUT, env=env,
                            start_new_session=(os.name != "nt"))
    b = Bridge(args.port)
    smoke = Smoke(b, game, args.still)
    ok = True
    try:
        b.connect(90)
        b.eval("require('src.tuning').timeScale=%g" % args.speed)
        # in a moon's map, or in its region of the planet's map when the
        # moons are built into it (T.mergedMoons)
        def inside(m):
            return ("return game.fieldId=='%s' or (game.regions and game.player and game.player.body"
                    " and game:areaAt(game.player.body:getPosition())=='%s')" % (m, m))
        steps = [
            ("earth idle", "return true", 30, None),
            ("out to Earth system space",
             "local T=require('src.tuning');local p=game.player.body;p:setPosition(0,game.arenaRadius+T.spaceHandoff+2000);p:setLinearVelocity(0,0)",
             30, "return game.fieldId==require('src.fields').spaceMap('earth') and (game.fieldId~='earth' or game.player.body:getX()^2+game.player.body:getY()^2>require('src.fields').earth.radius^2)"),
            ("into Luna",
             "local F=require('src.fields');local x,y=F.bodyCenter('luna',game.universe.clock);local vx,vy=F.bodyVelocity('luna',game.universe.clock);local p=game.player.body;p:setPosition(x,y+F.luna.radius*0.5);p:setLinearVelocity(vx,vy)",
             30, inside('luna')),
            ("Pluto", "game:loadField('pluto')", 20, None),
            ("out to Pluto system space",
             "local T=require('src.tuning');local p=game.player.body;p:setPosition(0,game.arenaRadius+T.spaceHandoff+2000);p:setLinearVelocity(0,0)",
             30, "return game.fieldId==require('src.fields').spaceMap('pluto') and (game.fieldId~='pluto' or game.player.body:getX()^2+game.player.body:getY()^2>require('src.fields').pluto.radius^2)"),
            ("into Milliways",
             "local F=require('src.fields');local x,y=F.bodyCenter('milliways',game.universe.clock);local vx,vy=F.bodyVelocity('milliways',game.universe.clock);local p=game.player.body;p:setPosition(x,y+F.milliways.radius*0.5);p:setLinearVelocity(vx,vy)",
             30, inside('milliways')),
            # an outpost (Fields.outposts): a one-station bubble out in the space
            ("Jupiter", "game:loadField('jupiter')", 20, None),
            ("out to Jupiter system space",
             "local T=require('src.tuning');local p=game.player.body;p:setPosition(0,game.arenaRadius+T.spaceHandoff+2000);p:setLinearVelocity(0,0)",
             30, "return game.fieldId==require('src.fields').spaceMap('jupiter') and (game.fieldId~='jupiter' or game.player.body:getX()^2+game.player.body:getY()^2>require('src.fields').jupiter.radius^2)"),
            ("into Mahakala (outpost)",
             "local F=require('src.fields');local x,y=F.bodyCenter('mahakala',game.universe.clock);local vx,vy=F.bodyVelocity('mahakala',game.universe.clock);local p=game.player.body;p:setPosition(x,y+F.mahakala.radius*0.5);p:setLinearVelocity(vx,vy)",
             30, "return game.fieldId=='mahakala' and game:locationEntity('station:mahakala_1')~=nil"),
            ("back to Earth system space",
             "game:loadField('earth');local T=require('src.tuning');local p=game.player.body;p:setPosition(0,game.arenaRadius+T.spaceHandoff+2000);p:setLinearVelocity(0,0)",
             30, "return game.fieldId==require('src.fields').spaceMap('earth') and (game.fieldId~='earth' or game.player.body:getX()^2+game.player.body:getY()^2>require('src.fields').earth.radius^2)"),
            ("waiting for a cycler", "return true", 1200,
             "local F=require('src.fields');for _,id in ipairs(F.systemBubbles('earth',game.universe.clock)) do if F[id].cycler then return true end end"),
            ("alongside the cycler",
             "assert(game.player and game.player.body,'no player ship: state '..tostring(game.state)..' map '..tostring(game.fieldId)) local F=require('src.fields');local c=game.universe.clock;for _,id in ipairs(F.systemBubbles('earth',c)) do if F[id].cycler then local x,y=F.bodyCenter(id,c);local vx,vy=F.bodyVelocity(id,c);local p=game.player.body;p:setPosition(x+F[id].radius+1500,y);p:setLinearVelocity(vx,vy);package.loaded.threshold_smoke=package.loaded.threshold_smoke or {seen={}};package.loaded.threshold_smoke.cycler=id end end",
             60, "local L=require('src.live_ships');for _,m in ipairs(L.maps(game)) do if m.scene.fieldId==package.loaded.threshold_smoke.cycler then return true end end",
             "if not (game.player and game.player.body) or game.fieldId==package.loaded.threshold_smoke.cycler or not game.space then return end local F=require('src.fields');local c=game.universe.clock;local x,y=F.bodyCenter(package.loaded.threshold_smoke.cycler,c);local vx,vy=F.bodyVelocity(package.loaded.threshold_smoke.cycler,c);local p=game.player.body;p:setPosition(x+F[package.loaded.threshold_smoke.cycler].radius+1500,y);p:setLinearVelocity(vx,vy)"),
            ("riding beside the cycler", "return true", 60, None,
             "if not (game.player and game.player.body) or game.fieldId==package.loaded.threshold_smoke.cycler or not game.space then return end local F=require('src.fields');local c=game.universe.clock;local x,y=F.bodyCenter(package.loaded.threshold_smoke.cycler,c);local vx,vy=F.bodyVelocity(package.loaded.threshold_smoke.cycler,c);local p=game.player.body;p:setPosition(x+F[package.loaded.threshold_smoke.cycler].radius+1500,y);p:setLinearVelocity(vx,vy)"),
        ]
        for step in steps:
            name, setup, seconds, until = step[:4]
            b.eval(setup)
            reached, last = smoke.run_for(name, seconds, until, step[4] if len(step) > 4 else None)
            print("%-28s %s  map=%s awake=%d maps=%d" % (name, "ok " if reached else "TIMEOUT", last["field"], last["awake"], last["maps"]))
            if not reached:
                smoke.failures.append("%s: never got there in %ds of game time" % (name, seconds))
                break
    except Exception as e:
        smoke.failures.append("error: %s" % e)
    finally:
        try:
            if os.name != "nt": os.killpg(game.pid, signal.SIGTERM)
            else: game.terminate()
            game.wait(10)
        except Exception:
            game.kill()
        log.close()
    text = open(os.path.join(save, "smoke.log")).read()
    for line in text.splitlines():
        if "Error" in line or "stack traceback" in line:
            smoke.failures.append("game log: " + line.strip()); break
    if smoke.failures:
        print("\nFAILED")
        for f in smoke.failures: print("  " + f)
        print("game log: " + os.path.join(save, "smoke.log"))
        sys.exit(1)
    shutil.rmtree(save, ignore_errors=True)
    print("\nALL SMOKE CHECKS PASSED")

if __name__ == "__main__":
    main()
