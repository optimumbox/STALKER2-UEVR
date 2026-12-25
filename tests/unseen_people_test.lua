-- Run from the repository's root: lua tests/unseen_people_test.lua
package.path = "artifact/scripts/?.lua;" .. package.path
local clock, tick, reset = 0, nil, nil
os.clock = function() return clock end
local config, people, me, next_id = {}, {}, nil, 0
local function id() next_id = next_id + 1 return next_id end
local function alive(o) if o.gone then error("touched something the game removed") end end
local function part(ticks) local a = id() local h = { on = ticks } h.IsComponentTickEnabled = function() alive(h) return h.on end h.SetComponentTickEnabled = function(_, v) alive(h) h.on = v end h.get_address = function() return a end return h end
local function person(seen, distance)
	local a, p = id(), { seen = seen, distance = distance, interval = 0, hair = { part(true), part(false) } }
	p.get_address = function() return a end
	p.CharacterMovement = { SetComponentTickIntervalAndCooldown = function(_, v) alive(p) p.interval = v end }
	p.Mesh = { WasRecentlyRendered = function() alive(p) return p.seen end }
	p.GetDistanceTo = function() return p.distance end
	p.K2_GetComponentsByClass = function() alive(p) return p.hair end
	return p
end
me = person(true, 0)
local statics = { GetAllActorsOfClass = function(_, _, _, out) out[1] = me for _, p in ipairs(people) do out[#out + 1] = p end end }
uevr = { api = { find_uobject = function(_, n) return { get_class_default_object = function() return statics end } end, get_local_pawn = function() return me end },
	sdk = { callbacks = { on_pre_engine_tick = function(f) tick = f end, on_script_reset = function(f) reset = f end } } }
package.preload["Config.CONFIG"] = function() return config end
local M = require("stalker2.unseen_people")
local function is(what, a, b) if a ~= b then error(string.format("%s: %s, expected %s", what, tostring(a), tostring(b)), 2) end end
local function looks(n) for _ = 1, n do clock = clock + 0.06 tick() end end

local seen, hidden, near = person(true, 9000), person(false, 9000), person(false, 500)
people = { seen, hidden, near }
looks(3)
is("someone in view keeps every frame", seen.interval, 0); is("and their hair", seen.hair[1].on, true)
is("someone unseen walks less often", hidden.interval, M.WALK_S); is("without hair updates", hidden.hair[1].on, false)
is("someone close keeps every frame", near.interval, 0); is("the player is left alone", me.interval, 0)
hidden.seen = true; looks(1)
is("the first look brings it back", hidden.interval, 0); is("with the hair", hidden.hair[1].on, true); is("hair that was off stays off", hidden.hair[2].on, false)
hidden.seen = false; looks(1); hidden.gone = true; hidden.hair[1].gone = true; people = { seen, near }; looks(3)
is("someone removed is forgotten", M.count(), 0)
people = {}; for i = 1, 10 do people[i] = person(false, 9000) end
looks(1); is("a few at a time", M.count(), M.PER_LOOK); looks(10); is("then everyone", M.count(), 10)
config.easyUnseenPeople = false; looks(1); is("switched off", M.count(), 0); is("all normal", people[1].interval, 0); is("all hair back", people[10].hair[1].on, true)
config.easyUnseenPeople = true; looks(10); reset(); is("scripts reloaded", people[5].interval, 0)
print("unseen people: all passed")
