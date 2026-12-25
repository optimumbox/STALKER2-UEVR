-- The off hand takes hold of a long gun's fore grip with the trigger, as the user has it in the Black Ops 3 mod.
--
-- Pull the off hand's trigger with that hand at the gun's fore grip: the drawn hand closes on the gun and stays there for as
-- long as the trigger is held, wherever the real hand goes. THE OFF HAND NEVER MOVES OR TURNS THE GUN: the firing hand (and
-- the weapon alignment, gun_align.lua) alone places it. This file must not write to the gun.
--
-- A pull that begins at the grip belongs to the gun until it ends; one that begins elsewhere stays the game's (the wheel).
local uevrUtils = require("libs/uevr_utils")
local Config = require("Config.CONFIG")
local gunAlign = require("stalker2.gun_align")
local gameState = require("stalker2.gamestate")
local twoHandedAim = require("stalker2.twohandedaim")

local M = {}

local TAKE, LET_GO, TOUCH = 0.65, 0.35, 0.12 -- of the whole pull
local FORE_GRIP_CM = 12      -- a grip nearer to the firing hand is a pistol's: left to the game
local STALE_S = 0.5          -- no input for so long (a menu): let go

local BONE = "jnt_l_hand"    -- where the game's own left hand holds each gun

local holding, mine, foreign = false, false, false
local owner = nil            -- which pad pulled
local in_reach_at = -1       -- when the hand was last seen at the grip
local input_at = -1
local held_gun = nil         -- its address
local told = false           -- the rest of the mod was told that both hands hold the gun

local q = gunAlign.math
local function add(a, b) return { a[1] + b[1], a[2] + b[2], a[3] + b[3] } end
local function sub(a, b) return { a[1] - b[1], a[2] - b[2], a[3] - b[3] } end
local function long(a) return math.sqrt(a[1] * a[1] + a[2] * a[2] + a[3] * a[3]) end
-- Unreal's place in gun_align's axes: right, up, back.
local function to(v) return { v.Y, v.Z, -v.X } end

local function tell(on)
	if on then
		TwoHandedStateActive, gameState.isTwoHanding, told = true, true, true
	elseif told then
		TwoHandedStateActive, gameState.isTwoHanding, told = false, false, false
	end
end

local function buzz(length)
	pcall(function()
		local vr = uevr.params.vr
		vr.trigger_haptic_vibration(0.0, length, 150.0, 1.0, Config.dominantHand == 1 and vr.get_left_joystick_source() or vr.get_right_joystick_source())
	end)
end

local function let_go()
	if holding then buzz(0.03) end
	holding = false
	tell(false)
end
M.release = let_go
function M.isHolding() return holding end

-- The pad, before anyone else but the alignment.
function M.onInput(state, user_index)
	if state == nil or (owner ~= nil and user_index ~= owner) then return end
	local pad = state.Gamepad
	local field = Config.dominantHand == 1 and "bLeftTrigger" or "bRightTrigger"
	local pull, now = pad[field] / 255, os.clock()
	if owner == nil and pull <= TOUCH then return end
	input_at = now
	if pull <= TOUCH then
		owner, mine, foreign = nil, false, false
		if holding then let_go() end
		return
	end
	if not mine and not foreign then
		mine = Config.offHandGrab ~= false and now - in_reach_at < 0.1
		foreign, owner = not mine, user_index
	end
	if foreign then return end
	if not holding and pull >= TAKE and now - in_reach_at < 0.1 then
		holding = true
		buzz(0.05)
	elseif holding and pull < LET_GO then
		let_go()
	end
	if holding then tell(true) end -- the left grip's own hold may have ended meanwhile
	pad[field] = 0
end

local function blocked()
	if Config.offHandGrab == false or gunAlign.isAdjusting() then return true end
	if _G.ptmBlocksTwoHanding ~= nil and _G.ptmBlocksTwoHanding() then return true end
	return twoHandedAim.isDisabledForWeapon()
end

-- Where the grip is, the gun lying as it does. A gun without that bone: a hand's reach ahead of the firing hand.
local function grip_of(weapon, firing)
	local bone = uevrUtils.fname_from_string(BONE)
	if weapon:DoesSocketExist(bone) then return to(weapon:GetSocketLocation(bone)) end
	local r = weapon:K2_GetComponentRotation()
	return add(firing, q.turn(q.from_angles(r.Pitch, r.Yaw, r.Roll), { 0, 0, -28 }))
end

-- Post stereo, once the gun is where the firing hand holds it. Only looks.
function M.onWeaponPlaced(weapon, long_gun, firing_hand, off_hand)
	local now, address = os.clock(), weapon:get_address()
	if holding and now - input_at > STALE_S then let_go(); owner, mine, foreign = nil, false, false end
	if not long_gun or firing_hand == nil or off_hand == nil or blocked() or (holding and held_gun ~= address) then
		let_go(); in_reach_at = -1
	end
	if holding then return end
	held_gun = address
	if not long_gun or firing_hand == nil or off_hand == nil or blocked() then return end
	local firing, off = to(firing_hand:K2_GetComponentLocation()), to(off_hand:K2_GetComponentLocation())
	local grip = grip_of(weapon, firing)
	local ahead = long(sub(grip, firing))
	if ahead >= FORE_GRIP_CM and ahead <= 90 and long(sub(off, grip)) <= (tonumber(Config.offHandGrabReach) or 14) then in_reach_at = now end
end

return M
