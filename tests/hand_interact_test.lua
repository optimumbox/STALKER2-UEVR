-- Run from the repository's root: lua tests/hand_interact_test.lua
package.path = "artifact/scripts/?.lua;" .. package.path
local clock, tick, on_event, sent, buzzes, zone, defers, busy = 0, nil, nil, {}, 0, false, false, false
os.clock = function() return clock end
XINPUT_GAMEPAD_LEFT_SHOULDER, XINPUT_GAMEPAD_RIGHT_SHOULDER, XINPUT_GAMEPAD_X = 0x100, 0x200, 0x4000
Handed = { Left = 0, Right = 1 }
local LB, RB, X = 0x100, 0x200, 0x4000
uevr = { api = { dispatch_custom_event = function(_, name, data) sent[#sent + 1] = name .. " " .. data end },
	params = { vr = { trigger_haptic_vibration = function() buzzes = buzzes + 1 end, get_left_joystick_source = function() end, get_right_joystick_source = function() end } },
	sdk = { callbacks = { on_lua_event = function(f) on_event = f end, on_script_reset = function() end } } }
local config = { dominantHand = 1 }
local game = {}
local function grip() return { IsLocked = function(g) return g.locked == true end, Lock = function(g) g.locked = true end, Unlock = function(g) g.locked = false end } end
local left, right = grip(), grip()
package.preload["stalker2.mag_reload"] = function() return { isHandOverlappingMag = function() return at_mag end } end
package.preload["libs/uevr_utils"] = function() return { registerPreEngineTickCallback = function(f) tick = f end, registerPreLevelChangeCallback = function() end } end
package.preload["libs/controllers"] = function() return { getController = function(id) return { get_address = function() return 100 + id end } end } end
package.preload["Config.CONFIG"] = function() return config end
package.preload["stalker2.gamestate"] = function() return game end
package.preload["stalker2.gripgesture"] = function() return { inZone = function() return zone end } end
package.preload["gestures.motioncontrollergestures"] = function() return { LeftGripAction = left, RightGripAction = right } end
physicalThrowDefersGrip = function() return defers end
ptmBlocksTwoHanding = function() return busy end
at_mag = false
local M = require("stalker2.hand_interact")

local function is(what, a, b) if a ~= b then error(string.format("%s: %s, expected %s", what, tostring(a), tostring(b)), 2) end end
-- One poll of the game: what goes in, what comes out.
local function poll(buttons, index, seen)
	clock = clock + 0.011
	local state = { Gamepad = { wButtons = buttons } }
	M.onGrips(state, index or 0)
	if seen ~= nil then is("what the rest of the mod sees", state.Gamepad.wButtons, seen) end
	M.onInput(state, index or 0)
	return state.Gamepad.wButtons
end
local function rest() for _ = 1, 30 do poll(0) end end
local function target(what) on_event("Stalker2.HandTarget", what) end

tick(); is("report", sent[#sent], "Stalker2.Hands 20.0 1 100 101")
clock = clock + 1; tick(); is("no news, no message", #sent, 1); clock = clock + 1.1; tick(); is("said again", #sent, 2)

is("nothing near", poll(RB), RB); rest()
target("right thing"); is("felt", buzzes, 1)
is("the squeeze uses it", poll(RB, 0, 0), X); is("held", poll(RB, 0, 0), X); is("no holster from the same squeeze", right.locked, true)
is("another pad, idle", poll(0, 1), 0); is("still held", poll(RB, 0, 0), X); rest()
is("let go", poll(0), 0); is("free again", right.locked, false)
is("the other hand", poll(LB), LB); rest()
is("a tap is long enough", poll(RB), X); is("after it", poll(0), X); rest(); is("over", poll(0), 0)

target("none"); poll(RB); target("right thing"); is("squeezed before it was near", poll(RB), RB); rest()
target("left item"); is("a loose item is taken in the hand", poll(LB), LB); rest()
target("left thing"); is("left", poll(LB, 0, 0), X); rest()
at_mag = true; is("at the magazine", poll(LB), LB); rest(); at_mag = false
zone = true; is("at a holster", poll(LB), LB); rest(); zone = false
defers = true; is("a grenade in the hand", poll(LB), LB); rest(); defers = false
busy = true; is("reloading", poll(LB), LB); rest(); clock = clock + 1; tick()
is("a busy hand is not reported", sent[#sent], "Stalker2.Hands 20.0 1 0 101"); busy = false
game.isTwoHanding = true; is("both hands on the gun", poll(LB), LB); rest(); game.isTwoHanding = false
game.inMenu = true; is("in a menu", poll(LB), LB); rest(); clock = clock + 1; tick(); is("off", sent[#sent], "Stalker2.Hands off")
local n = #sent; clock = clock + 1; tick(); is("said once", #sent, n); game.inMenu = false
target("right thing"); poll(RB); game.inMenu = true; is("a menu opened by it", poll(RB), 0); game.inMenu = false; rest()
config.handInteract = false; is("switched off", poll(RB), RB); rest()
print("hand_interact: all right")
