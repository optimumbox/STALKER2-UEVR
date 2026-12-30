-- Run from the repository's folder: lua tests/wheel_button_test.lua
package.path = "artifact/scripts/?.lua;" .. package.path
local t = 100
os.clock = function() return t end
print = (function(p) return function(s) if not tostring(s):find("^%[Wheel%]") then p(s) end end end)(print)
local kind, force, on, stick = "index", { active = true, value = 0 }, {}, { 0, 0 }
UEVR_Vector2f = { new = function() return { x = 0, y = 0 } end }
uevr = { params = { vr = {
	get_left_joystick_source = function() return 0 end, get_right_joystick_source = function() return 1 end,
	get_controller_type = function() return kind end,
	get_action_handle = function(n) return n:match("[^/]+$") end,
	get_action_axis = function(a) assert(a == "TrackpadForce"); return force end,
	is_action_active = function(a, s) return on[a .. s] == true end,
	get_joystick_axis = function(_, out) out.x, out.y = stick[1], stick[2] end,
} } }
local W
local function fresh(hand)
	Config = { dominantHand = hand, vrWheel = {} }
	package.loaded["stalker2.wheel_button"] = nil
	W = require("stalker2.wheel_button")
	kind, force, on, stick = "index", { active = true, value = 0 }, {}, { 0, 0 }
end
local function poll(buttons, trigger)
	t = t + 0.01
	local s = { Gamepad = { wButtons = buttons or 0 } }
	W.poll(s)
	return W.read(trigger or 0), s.Gamepad.wButtons
end
local function run(n, buttons) local d, b; for _ = 1, n do d, b = poll(buttons) end return d, b end

-- other controllers, an old backend: the trigger, with its hysteresis
for _, set in ipairs({ function() kind = "touch" end, function() force = { active = false, value = 0 } end,
	function() kind = "unknown" end }) do
	fresh(1); set()
	assert(not poll(0, 100) and poll(0, 200) and poll(0, 60) and not poll(0, 40))
	assert(W.hand() == 0 and not W.usesTrackpad())
end

-- Index: the trackpad only
fresh(1)
assert(not poll(0, 255), "the trigger must not open it"); assert(W.usesTrackpad() and W.hand() == 1)
force.value = 0.2; assert(not poll()); force.value = 0.3; assert(poll()); force.value = 0.12; assert(poll()); force.value = 0.05; assert(not poll())
Config.vrWheel.trackpadPress = 0.6; force.value = 0.5; assert(not poll()); force.value = 0.7; assert(poll()); force.value = 0; assert(not poll())
kind = "unknown"; t = t + 2; assert(not poll(0, 255) and W.usesTrackpad(), "asleep: still an Index")
fresh(0); poll(); assert(W.hand() == 0)

-- walking, thumb lands and presses: no D-pad before, during or after, until the thumb is off
fresh(1); poll(); stick = { 0, 1 }; on.ThumbrestTouchRight1 = true
local _, b = run(5, 0x0001); assert(b == 0, "landing")
force.value = 0.5; _, b = run(50, 0x0001); assert(b == 0, "held")
force.value = 0; _, b = run(50, 0x0001); assert(b == 0, "after the wheel")
on.ThumbrestTouchRight1 = nil; run(3); stick = { 0, 0 }
-- the shift itself: touch, then the stick: at once; walking and resting the thumb: after a moment
on.ThumbrestTouchRight1 = true; poll(); stick = { 0, 1 }; _, b = poll(0x0001); assert(b == 1, "shift at once")
on.ThumbrestTouchRight1 = nil; poll(); on.ThumbrestTouchRight1 = true
_, b = run(10, 0x0001); assert(b == 0); _, b = run(20, 0x0001); assert(b == 1, "shift while walking")
-- a D-pad press without the touch is never touched
on.ThumbrestTouchRight1 = nil; _, b = run(3, 0x0004); assert(b == 4)

-- the lower part of the pad = B: not with a press, but as a tap and as a hold
local function touch(yes) on.ThumbrestTouchRight1, on.AButtonLeft1 = yes, yes end
fresh(1); poll(); touch(true); _, b = run(5, 0x2000); assert(b == 0)
force.value = 0.5; _, b = run(40, 0x2000); assert(b == 0); force.value = 0; touch(nil)
_, b = run(1); assert(b == 0, "no tap after the wheel")
touch(true); run(10, 0x2000); touch(nil); _, b = poll(); assert(b == 0x2000, "a tap counts"); _, b = run(20); assert(b == 0)
touch(true); _, b = run(40, 0x2000); assert(b == 0x2000, "a hold counts"); touch(nil); _, b = run(1); assert(b == 0)
-- the real button on the left controller passes, also in the wheel
touch(true); on.AButtonLeft0 = true; force.value = 0.5; _, b = run(5, 0x2000); assert(b == 0x2000)
-- a menu in between: nothing left over
fresh(1); poll(); touch(true); run(5, 0x2000); touch(nil); t = t + 3; _, b = poll(); assert(b == 0)
print("wheel_button: all right")
