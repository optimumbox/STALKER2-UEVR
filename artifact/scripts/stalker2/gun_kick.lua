-- The gun kicks in the hand with each shot, and the headset view stays still.
--
-- The game animates recoil on the character's head, on which its camera sits: with each shot the view's pitch rises
-- above the aim by about half a degree and falls back, more for heavier guns. The backend keeps that out of the
-- headset; here the same curve, enlarged, moves the gun instead.
--
-- Only the drawn gun moves. The game's own tick sees it where the hand holds it, so shots go where they always went.
local uevrUtils = require("libs/uevr_utils")
local Config = require("Config.CONFIG")

local M = {}

local RISE = 6.0         -- degrees of muzzle rise for each degree of the game's
local BACK_CM = 3.0      -- cm back for each degree of the game's
local MAX_RISE = 8.0
local MAX_BACK_CM = 4.0
local EASE = 0.5         -- share of the way to the new kick each frame: no jump when firing ends

local wanted, shown = 0, 0
local moved = nil        -- where the hand holds it, while it is drawn elsewhere

local function angle(a) return (a + 180) % 360 - 180 end

local function firing(pawn)
	local ok, state = pcall(function() return pawn.Mesh.AnimScriptInstance.WeaponPushbackData.State end)
	return ok and state ~= nil and state ~= 0
end

local function place(weapon, x, y, z, pitch, yaw, roll)
	weapon:K2_SetWorldLocationAndRotation(uevrUtils.vector(x, y, z), uevrUtils.rotator(pitch, yaw, roll), false, reusable_hit_result, false)
end

-- early stereo callback: the game's view, before the headset is added
function M.onGameView(pitch)
	wanted = 0
	if Config.gunKick == false or Config.recoil then return end
	pcall(function()
		local pawn = uevr.api:get_local_pawn(0)
		if not firing(pawn) then return end
		wanted = math.max(0, angle(pitch - uevr.api:get_player_controller(0).ControlRotation.Pitch))
	end)
end

-- post stereo, once the gun is where the hand holds it
function M.onWeaponPlaced(weapon)
	shown = shown + (wanted - shown) * EASE
	if shown < 0.005 then shown = 0 return end
	local rise, back = math.min(shown * RISE, MAX_RISE), math.min(shown * BACK_CM, MAX_BACK_CM)
	local loc, rot = weapon:K2_GetComponentLocation(), weapon:K2_GetComponentRotation()
	moved = { address = weapon:get_address(), x = loc.X, y = loc.Y, z = loc.Z, pitch = rot.Pitch, yaw = rot.Yaw, roll = rot.Roll }
	local ahead = weapon:GetForwardVector()
	place(weapon, loc.X - ahead.X * back, loc.Y - ahead.Y * back, loc.Z - ahead.Z * back, rot.Pitch + rise, rot.Yaw, rot.Roll)
end

-- back in the hand before the game's own tick
uevrUtils.registerPreEngineTickCallback(function()
	local was = moved
	moved = nil
	if was == nil then return end
	pcall(function()
		local weapon = uevr.api:get_local_pawn(0).Mesh.AnimScriptInstance.WeaponData.WeaponMesh
		if weapon == nil or weapon:get_address() ~= was.address then return end
		place(weapon, was.x, was.y, was.z, was.pitch, was.yaw, was.roll)
	end)
end)

return M
