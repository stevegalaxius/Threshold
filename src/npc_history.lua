--[[
	What passed between a captain and the player (B-074): a short log on the
	A-Life record, so it saves, goes online and offline with the record, and
	any system can read it (hails, and later wants, deals and quests).

	  r.history = { log = { {clock, kind, n}, ... }, totals = { [kind] = n } }

	The log keeps the last T.historyKeep entries; a kind repeated within
	T.historyMerge folds into the last entry (n counts them), so a long
	fight is one line. Totals count every entry, forever.

	It's a scaffold: kinds are registered in H.KINDS with how they read and
	whether they were good or bad for the captain (tone). Readers skip kinds
	they don't know, so a save from an older or newer build still loads,
	and a kind can be added or removed without touching the saved data.
	Writers call H.note(u, r, kind) from where the thing already happens:

	  rescued     you brought it fuel when it was stranded (src/quests.lua)
	  shot        you shot it (Rep.shipHit)
	  hired       it signed on with you (src/squads.lua, S.hire)
	  released    you let it go (S.dismiss)
	  quit        it left your squad, unpaid or poached
	  robbed_you  it robbed you as a pirate (src/robbery.lua)
  outraced, outraced_you, fought_beside, pulled_out
              how a race for a deadspace complex went (src/deadspace.lua)
]]
local T=require('src.tuning')
local H={}

H.KINDS={
 rescued={tone=1,text='You brought fuel when it was stranded'},
 shot={tone=-1,text='You shot at it'},
 hired={tone=0,text='Flew in your squad'},
 released={tone=0,text='You released it from your squad'},
 quit={tone=-1,text='Quit your squad'},
 robbed_you={tone=0,text='Robbed you'},
 outraced={tone=-1,text='You beat it to a complex'},
 outraced_you={tone=0,text='Beat you to a complex'},
 fought_beside={tone=1,text='Fought beside you in a complex'},
 pulled_out={tone=1,text='You pulled it out of a losing fight'},
}

function H.of(r)
 if not r then return nil end
 r.history=r.history or {log={},totals={}}
 r.history.log=r.history.log or {}
 r.history.totals=r.history.totals or {}
 return r.history
end

function H.note(u,r,kind)
 if not r or not H.KINDS[kind] then return end
 local h=H.of(r)
 local clock=u and u.clock or 0
 local last=h.log[#h.log]
 h.totals[kind]=(h.totals[kind] or 0)+1
 if last and last.kind==kind and clock-last.clock<T.historyMerge then
  last.n=(last.n or 1)+1;last.clock=clock
  return
 end
 h.log[#h.log+1]={clock=clock,kind=kind,n=1}
 while #h.log>T.historyKeep do table.remove(h.log,1) end
end

-- How many times kind happened between you (0 when never).
function H.count(r,kind)
 local h=r and r.history
 return h and h.totals and h.totals[kind] or 0
end

-- The log newest first, as readable lines: { text, clock, n, tone }.
-- Kinds this build doesn't know are skipped.
function H.lines(r)
 local out={}
 local h=r and r.history
 for i=#(h and h.log or {}),1,-1 do
  local e=h.log[i];local k=H.KINDS[e.kind]
  if k then out[#out+1]={text=k.text,clock=e.clock,n=e.n or 1,tone=k.tone} end
 end
 return out
end

return H
