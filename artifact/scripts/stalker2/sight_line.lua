-- Shots land where the sights point: tells stalker2_uevr.dll which sights the gun in the hand has ("Shots" in src/Plugin.cpp,
-- which does the work at the moment of a shot).
--   iron   the gun's own: they sit some cm above the bore (5.6 on the AKU) and look along it
--   dot    a collimator, with the line of its dot (Base/scope.lua) in the gun's own space
--   bore   a gun without that socket, or any other optic: a scope's picture is taken along the bore itself, nothing to put right
-- Said only when it changes: other plugins write every such message to the log.
local uevrUtils = require("libs/uevr_utils")
local Config = require("Config.CONFIG")
local gameState = require("stalker2.gamestate")

local M = {}

local EVERY_S = 0.25
local next_at, told_on, told_sight = 0, nil, nil

local function name_of(mesh)
	local ok, name = pcall(function() return (mesh.StaticMesh or mesh.SkeletalMesh):get_fname():to_string() end)
	return ok and name or ""
end

function M.describe(address, optic, dot)
	if optic == nil then return "iron" end
	if dot == nil or dot.address ~= address or not optic:find("ColimScope", 1, true) then return "bore" end
	return string.format("dot %.2f %.2f %.2f %.4f %.4f %.4f", dot.at.X, dot.at.Y, dot.at.Z, dot.along.X, dot.along.Y, dot.along.Z)
end

uevrUtils.registerPreEngineTickCallback(function()
	local now = os.clock()
	if now < next_at then return end
	next_at = now + EVERY_S
	local on = Config.shotsFollowSights ~= false
	if on ~= told_on then
		told_on = on
		uevr.api:dispatch_custom_event("Stalker2.ShotsFollowSights", on and "1" or "0")
	end
	if not on then return end
	pcall(function()
		local weapon = uevr.api:get_local_pawn(0).Mesh.AnimScriptInstance.WeaponData.WeaponMesh
		if weapon == nil then return end
		local optic = gameState:get_scope_mesh(weapon)
		local sight = M.describe(weapon:get_address(), optic and name_of(optic), _G.colimSightLine)
		if sight == "iron" and not weapon:DoesSocketExist(uevrUtils.fname_from_string("AimSocket")) then sight = "bore" end
		if sight ~= told_sight then
			told_sight = sight
			uevr.api:dispatch_custom_event("Stalker2.Sight", sight)
		end
	end)
end)

uevr.sdk.callbacks.on_lua_event(function(name)
	if name == "Stalker2.PluginReady" then told_on, told_sight = nil, nil end
end)

return M
