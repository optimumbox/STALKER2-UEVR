-- stalker2/wheel_button.lua - which button opens the weapon wheel.
--
-- Index controllers: a press on the trackpad of the weapon hand (right-handed: the right one). Their left trigger does
-- not open the wheel. All other controllers: the off hand's trigger, as before.
--
-- The Index trackpad has no click, only a press force (0..1), which needs a UEVR backend with the "TrackpadForce"
-- action. An older backend, or own SteamVR bindings without the trackpad, never deliver it: the trigger stays then.
--
-- Touching the same trackpad can have a meaning of its own in UEVR's bindings: the D-pad shift (thumbrest touch + the
-- other hand's stick), and a face button for a part of the pad. The thumb always touches before it presses, so M.poll
-- keeps those from the game when the touch becomes a press, until the thumb has left the pad.

local M = {}

local ACTION = "/actions/default/in/"
local LOOK_EVERY_S = 1.0       -- controllers are changed rarely
local PRESS_DEFAULT = 0.25     -- Config.vrWheel.trackpadPress
local LET_GO_PART = 0.4        -- held on until the force falls below this part of it
local DECIDE_S = 0.25          -- a touch may still become a press for this long
local TAP_S = 0.08             -- a tap that was held back reaches the game for this long
local GAP_S = 0.5              -- not polled for longer (a menu): start afresh
local STICK_OUT = 0.3
local DPAD = 0x000F
-- Face buttons that can only come from the trackpad when that hand's source reports them: they sit on the other hand.
local FOREIGN = {
	[1] = { { "AButtonLeft", 0x2000 }, { "BButtonLeft", 0x8000 } },
	[0] = { { "AButtonRight", 0x1000 }, { "BButtonRight", 0x4000 } },
}

local handles = {}
local lookAt = -1
local isIndex = false
local delivered = false        -- the trackpad's force has been seen to arrive
local down = false             -- the wheel button, with hysteresis
local polledAt = -1
local touching, landedAt, stickWasOut, spent = false, 0, false, false
local heldBack, tapBits, tapUntil = 0, 0, 0
local axis = nil

local function weaponHand() return Config.dominantHand ~= 0 and 1 or 0 end

local function source(hand)
	local vr = uevr.params.vr
	if hand == 1 then return vr.get_right_joystick_source() end
	return vr.get_left_joystick_source()
end

local function handle(name)
	if handles[name] == nil then handles[name] = uevr.params.vr.get_action_handle(ACTION .. name) end
	return handles[name]
end

local function active(name, hand) return uevr.params.vr.is_action_active(handle(name), source(hand)) end

local function look(now)
	if now >= lookAt or now < lookAt - LOOK_EVERY_S then
		lookAt = now + LOOK_EVERY_S
		local kind = uevr.params.vr.get_controller_type(source(weaponHand()))
		if kind ~= "unknown" then isIndex = kind == "index" end -- unknown: asleep, or SteamVR's menu is open
	end
end

local function stickOut(hand)
	if axis == nil then axis = UEVR_Vector2f.new() end
	uevr.params.vr.get_joystick_axis(source(hand), axis)
	return axis.x * axis.x + axis.y * axis.y > STICK_OUT * STICK_OUT
end

-- true: the trackpad opens the wheel, the trigger does not
function M.usesTrackpad() return isIndex and delivered end

-- the hand with the wheel button: 0 = left, 1 = right
function M.hand()
	if M.usesTrackpad() then return weaponHand() end
	return 1 - weaponHand()
end

local function forget()
	down, touching, spent = false, false, false
	heldBack, tapBits, tapUntil = 0, 0, 0
end

-- The pad's face buttons that come from the touched trackpad, not from a real button.
local function fromTrackpad(buttons, hand)
	local bits = 0
	for _, f in ipairs(FOREIGN[hand]) do
		if buttons & f[2] ~= 0 and active(f[1], hand) and not active(f[1], 1 - hand) then bits = bits | f[2] end
	end
	return bits
end

local function follow(state, now)
	look(now)
	if not isIndex then return end
	local hand = weaponHand()
	local force = uevr.params.vr.get_action_axis(handle("TrackpadForce"), source(hand))
	if force.active and not delivered then
		delivered, down = true, false
		print("[Wheel] opens with the trackpad")
	end
	if not delivered then return end
	if now - polledAt > GAP_S then forget() end
	polledAt = now

	local value = force.active and force.value or 0
	local press = math.max(0.02, math.min(0.95, tonumber(Config.vrWheel and Config.vrWheel.trackpadPress) or PRESS_DEFAULT))
	if value > press then down = true elseif value < press * LET_GO_PART then down = false end

	local pad = state.Gamepad
	local touch = down or active(hand == 1 and "ThumbrestTouchRight" or "ThumbrestTouchLeft", hand)
	if touch and not touching then
		landedAt, stickWasOut, spent, heldBack = now, stickOut(1 - hand), false, 0
	elseif touching and not touch then
		if heldBack ~= 0 and not spent then tapBits, tapUntil = heldBack, now + TAP_S end -- only a tap: it counts
		spent, heldBack = false, 0
	end
	touching = touch
	if down then spent, tapBits = true, 0 end

	if touch then
		local early = now - landedAt < DECIDE_S
		if spent or early then
			local bits = fromTrackpad(pad.wButtons, hand)
			heldBack = heldBack | bits
			pad.wButtons = pad.wButtons & ~bits
			-- A stick pushed after the touch is meant as D-pad at once; one that was out already was walking.
			if spent or stickWasOut then pad.wButtons = pad.wButtons & ~DPAD end
		else
			heldBack = 0 -- a resting thumb: the game has it now
		end
	elseif tapBits ~= 0 then
		if now < tapUntil then pad.wButtons = pad.wButtons | tapBits else tapBits = 0 end
	end
end

-- Every pad poll in the game, before anyone else sees the pad.
function M.poll(state)
	if state ~= nil then pcall(follow, state, os.clock()) end
end

-- Once per pad poll, where the pad is remapped. trigger: the off hand's trigger, 0..255. true = the wheel button is held.
function M.read(trigger)
	if not M.usesTrackpad() then
		if trigger > 125 then down = true elseif trigger < 50 then down = false end
	end
	return down
end

return M
