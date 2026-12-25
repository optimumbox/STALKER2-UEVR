-- Run from the repository's folder: lua tests/flashlight_test.lua
package.path = "artifact/scripts/?.lua;" .. package.path
local t, on, works, has, timers, keys = 0, false, true, true, {}, 0
os.clock = function() return t end
package.preload["libs/uevr_utils"] = function() return { setTimeout = function(_, f) timers[#timers + 1] = f end } end
local pawn = { IsEnabledFlashlight = function() return on end,
	ForceTurnOnFlashlight = function() if works then on = true end end,
	ForceTurnOffFlashlight = function() if works then on = false end end }
uevr = { api = { get_local_pawn = function() return has and pawn or nil end } }
local F = require("stalker2.flashlight")
local function key() keys = keys + 1 end
local function go() t = t + 1; F.toggle(key); for _, f in ipairs(timers) do f() end timers = {} end
go(); assert(on and keys == 0)
F.toggle(key); assert(on, "at once again: ignored")
go(); assert(not on and keys == 0)
works = false; go(); assert(keys == 1, "did not change: key")
has = false; go(); assert(keys == 2, "no pawn: key")

-- the grip: { held, seconds }
local function squeezes(list)
	t = t + 5
	local n, was = 0, false
	for _, s in ipairs(list) do
		for _ = 1, math.floor(s[2] / 0.011 + 0.5) do
			t = t + 0.011
			if F.new_squeeze(s[1], s[1] and not was) then n = n + 1 end
			was = s[1]
		end
	end
	return n
end
assert(squeezes({ { true, 0.4 }, { false, 0.4 }, { true, 0.4 } }) == 2, "two squeezes")
assert(squeezes({ { true, 1 }, { false, 0.05 }, { true, 1 }, { false, 0.1 }, { true, 0.3 }, { false, 0.03 }, { true, 1 } }) == 1, "a wavering hold")
assert(squeezes({ { true, 0.1 }, { false, 0.25 }, { true, 0.1 }, { false, 0.25 }, { true, 0.1 } }) == 3, "quick but let go")
print("flashlight: all right")
