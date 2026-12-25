-- Clears the milky veil from the pictures in scopes and binoculars.
--
-- The world's fog is lit by the sky. In the player's own view Lumen works out how much of the sky's light gets to a place. The
-- camera of a scope has no Lumen (it would need a second light scene of its own), so its fog got the sky's full light everywhere:
-- a pale, pinkish veil. The sky light has a share for just this kind of fog. Views with Lumen never read it, so only scopes change.
-- Measured 2026-12-25 in four directions: such fog looks like the real one at a share of 0.41 to 0.59 of the game's own.
local uevrUtils = require("libs/uevr_utils")
local Config = require("Config.CONFIG")

local M = {}

local LOOK_S = 2.0
local class, statics, system = nil, nil, nil
local light, usual, given, next_look = nil, nil, nil, 0

local function find()
	class = class or uevr.api:find_uobject("Class /Script/Stalker2.WeatherController")
	statics = statics or uevr.api:find_uobject("Class /Script/Engine.GameplayStatics"):get_class_default_object()
	local world = uevrUtils.get_world()
	if class == nil or statics == nil or world == nil then return nil end
	local weather = statics:GetActorOfClass(world, class)
	return weather ~= nil and weather.SkyLight or nil
end

local function forget() light, usual, given, next_look = nil, nil, nil, 0 end

local function give_back()
	if light ~= nil and given ~= nil and uevrUtils.validate_object(light) then light:SetVolumetricScatteringIntensity(usual) end
	forget()
end

-- Without Lumen the player's own fog reads the share as well: hands off then.
-- (Asked through the engine: UEVR's own list of console variables can hang the game, see Entry.lua.)
local function has_lumen()
	system = system or uevr.api:find_uobject("Class /Script/Engine.KismetSystemLibrary"):get_class_default_object()
	return system:GetConsoleVariableIntValue("r.DynamicGlobalIlluminationMethod") == 1
end

-- To be called while such a picture is shown, as often as one likes.
function M.keep()
	local now = os.clock()
	if now < next_look then return end
	next_look = now + LOOK_S
	pcall(function()
		if light ~= nil and not uevrUtils.validate_object(light) then forget() next_look = now + LOOK_S end
		local share = tonumber(Config.scopeHaze) or 0.45
		if share >= 1.0 or not has_lumen() then
			if light ~= nil then give_back() next_look = now + LOOK_S end
			return
		end
		light = light or find()
		if light == nil then return end
		local value = light.VolumetricScatteringIntensity
		if value == nil then return end
		-- Not what was given last: the game's own, also after it has set it anew.
		if given == nil or math.abs(value - given) > 0.001 then usual = value end
		local want = usual * math.max(share, 0.0)
		if math.abs(value - want) > 0.001 then light:SetVolumetricScatteringIntensity(want) end
		given = want
	end)
end

uevrUtils.registerPreLevelChangeCallback(forget)
uevr.sdk.callbacks.on_script_reset(function() pcall(give_back) end)

return M
