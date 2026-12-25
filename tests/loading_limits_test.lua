-- Run from the repository's root: lua tests/loading_limits_test.lua
package.path = "artifact/scripts/?.lua;" .. package.path
local clock, tick, reset = 0, nil, nil
os.clock = function() return clock end
local config, pawn, cvars, writes = {}, nil, {}, 0
local function cvar(value) return { value = value, get_float = function(s) return s.value end, set_float = function(s, v) writes = writes + 1 s.value = v end } end
local function person(id, x) return { at = { X = x, Y = 0 }, CharacterMovement = {}, get_address = function() return id end, K2_GetActorLocation = function(s) return s.at end } end
uevr = { api = { get_local_pawn = function() return pawn end, get_console_manager = function() return { find_variable = function(_, n) return cvars[n] end } end },
	sdk = { callbacks = { on_pre_engine_tick = function(f) tick = f end, on_script_reset = function(f) reset = f end } } }
package.preload["Config.CONFIG"] = function() return config end
local M = require("stalker2.loading_limits")
local function is(what, a, b) if a ~= b then error(string.format("%s: %s, expected %s", what, tostring(a), tostring(b)), 2) end end
local function wait(s) for _ = 1, s * 10 do clock = clock + 0.1 tick() end end
local A, B, P, V = "s.AsyncLoadingTimeLimit", "s.LevelStreamingActorsUpdateTimeLimit", "gsc.GC.SoftCeilingMaxPurgeMsPerFrame", "r.VT.MaxReleasedPerFrame"
cvars[A], cvars[B], cvars[P], cvars[V] = cvar(3), cvar(0.5), cvar(8), cvar(0) -- the others do not exist in this game version

wait(30) is("nobody there: as it was", cvars[A].value, 3)
pawn = person(1, 0) wait(8) is("just arrived: as it was", cvars[A].value, 3)
wait(5) is("walking about", cvars[A].value, 1) is("and the clean-up", cvars[P].value, 3) is("a lower limit stays", cvars[B].value, 0.5) is("no limit becomes one", cvars[V].value, 1)
local n = writes wait(30) is("nothing is written twice", writes, n)
for _ = 1, 60 do pawn.at = { X = pawn.at.X + 900, Y = 0 } wait(1) end is("a run is no journey", cvars[A].value, 1)
pawn.at = { X = 900000, Y = 0 } wait(2) is("a journey brings back the game's own", cvars[A].value, 3) is("all of them", cvars[P].value, 8)
wait(12) is("and later the small bites", cvars[A].value, 1)
cvars[A].value = 5 wait(2) is("the game set it again", cvars[A].value, 1) pawn = nil wait(2) is("its newest value comes back", cvars[A].value, 5)
pawn = person(2, 0) wait(5) is("a new character settles first", cvars[A].value, 5) wait(8) is("then small", cvars[A].value, 1)
config.smallLoadingBites = false wait(2) is("switched off", cvars[A].value, 5) config.smallLoadingBites = nil wait(2) is("and on", cvars[A].value, 1)
reset() is("scripts gone", cvars[A].value, 5) is("everything back", cvars[P].value, 8) is("no limit again", cvars[V].value, 0)
print("loading limits: all passed")
