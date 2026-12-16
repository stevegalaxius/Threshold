--[[
	Satellite stops: the one way an NPC visits a satellite. A satellite is
	not a travelgraph node, so a stop is reached in two parts:

	  1. travel to the satellite's anchor node in its field (any job route,
	     ending at that node: src/sat_jobs.lua J.places)
	  2. from there, a work action on the satellite's berth (the
	     "satellite" action target in src/sat_jobs.lua), which flies out,
	     holds on the berth for the stop's stay, then runs its effect

	Both parts run online (the ship really flies out and sits there) and
	offline (the same travel and hold time), through the ordinary action
	system (src/npc_actions.lua).

	Every satellite visit is a purpose registered here:

	  S.register(name, {
	    stay   = seconds on the berth, or function(ctx, target) -> seconds
	    effect = function(ctx, target, a) -> 'done' | 'failed', reason
	             (runs once the stay is over; a.held is the time held)
	    missing = reason when the satellite is gone (default "satellite gone")
	  })

	and a job asks for one from its nextAction with S.next(ctx, sat, name,
	state), which returns the action to take now (fly out, or wait off the
	node while the berth is taken) or nil. `state` is any table the job
	keeps (its task): S.next keeps its wait timer there.

	Purposes so far: satservice (refuel and launch jobs), hubservice (an
	NPC buying off a hub's shelf), fobdeliver (a ship delivered to a
	forward base's mooring).
]]
local Actions=require('src.npc_actions')
local L=require('src.locations')
local S={purposes={}}
S.waitStay=25        -- seconds to wait off the node while the berth is taken

local function Sat() return require('src.satellites') end

-- A free berth of satellite s for operation, as a work action, or nil.
function S.freeBerth(ctx,s,operation)
 local e=ctx.game and (ctx.game.holds and ctx.game:holds(s.field) or ctx.game.fieldId==s.field) and Sat().entity(ctx.game,s.id)
 -- (a satellite with no docking module still has one spot to work from)
 for i=1,math.max(1,Sat().berthCount(s)) do
  local spec={kind='work',operation=operation,target={provider='satellite',id=s.id,berth=i}}
  local target=Actions.targets.satellite.resolve(ctx,spec.target)
  if target and Actions.available(ctx,target) and not Sat().playerOn(e,i) then return spec end
 end
end

-- The action for a stop at satellite s, for a ship idle at the stop's
-- anchor node (node): fly out to a free berth, or wait off the node a
-- while when none is free. nil when there's nothing to do yet.
function S.next(ctx,s,operation,state,node)
 local r=ctx.r
 if r.state~='idle' then return end
 if node and L.canonical(r.node or '')~=L.canonical(node) then return end
 if r.action and r.action.kind=='work' then return r.action end
 local spec=S.freeBerth(ctx,s,operation)
 if not spec then
  state.waitUntil=ctx.clock+S.waitStay
  return {kind='hold',key='satwait/'..s.id..'/'..state.waitUntil,target={provider='location',id=node or r.node},untilTime=state.waitUntil}
 end
 if state.waitUntil and ctx.clock<state.waitUntil then return end
 return spec
end

-- Register a purpose (see the top of this file).
function S.register(name,def)
 S.purposes[name]=def
 local function hold(ctx,target,dt,a)
  -- the player holds the berth: wait
  if Sat().playerOn(target.entity,target.berth) then return 'running' end
  a.held=(a.held or 0)+dt
  local stay=def.stay;if type(stay)=='function' then stay=stay(ctx,target) end
  if a.held<(stay or 0) then return 'running' end
  return def.effect(ctx,target,a)
 end
 Actions.registerOperation(name,{
  distance=function() return 0 end,
  inRange=function(ctx,target)
   local x,y=ctx.e.body:getPosition()
   return (x-target.x)^2+(y-target.y)^2<(target.entity and 120 or 400)^2
  end,
  offline=hold,
  online=function(ctx,target,dt,a)
   -- hold station on the berth, matching the satellite's drift
   local e=ctx.e;local vx,vy=e.body:getLinearVelocity()
   ctx.AI.driveVelocity(e,target.vx or 0,target.vy or 0,(target.vx or 0)-vx,(target.vy or 0)-vy,e.def.ai.throttle)
   if target.entity then
    local ex,ey=target.entity.body:getPosition()
    e.intent.aimX,e.intent.aimY=ex,ey
   end
   return hold(ctx,target,dt,a)
  end,
  missing=function() return 'failed',def.missing or 'satellite gone' end,
 })
end

return S
