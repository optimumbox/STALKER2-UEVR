-- Keeps sunlight and its shadows from flickering back and forth (Config.steadySun).
--
-- The game's clock runs 24 times as fast as a real one, and its weather controller turns the sun a hair (0.005 degrees) eight times
-- a second. Every turn draws all sun shadows anew, and light that falls through leaves and broken windows comes out a little
-- different each time: soft patches jump between light and dark. Measured 2026-12-24 in the house of the first save: up to 700 of
-- 57600 picture areas jump at every step, 20 while the sun stands still. No shadow setting takes the jump away.
--
-- So the sun is turned seldom, and then best while the head turns quickly, when nobody sees it. The clock itself runs on as ever.
local uevrUtils = require("libs/uevr_utils")
local Config = require("Config.CONFIG")

local M = {}

local SELDOM_S = 6.0        -- at the latest
local SOONEST_S = 1.0       -- while the head turns
local TURNING = 60          -- degrees a second
local USUAL_S = 0.125       -- the game's own, should it not be readable
local CHANGING = 0.15       -- the sun's strength changed by this share from one turn to the next: an emission or the last light...
local CHANGING_S = 10.0     -- ...then the game does it its own way for this long
local SEARCH_S = 3.0

local pose, turn = Vector3f.new(0, 0, 0), Quaternionf.new(0, 0, 0, 0)
local controller, class, statics, usual = nil, nil, nil, nil
local interval = nil        -- what was set last
local next_search, last_yaw, last_at, turned_at, strength, usual_until, due = 0, nil, 0, 0, nil, 0, false

local function forget()
	controller, usual, interval, last_yaw, strength, usual_until = nil, nil, nil, nil, nil, 0
end

local function find()
	class = class or uevr.api:find_uobject("Class /Script/Stalker2.WeatherController")
	statics = statics or uevr.api:find_uobject("Class /Script/Engine.GameplayStatics"):get_class_default_object()
	local world = uevrUtils.get_world()
	if class == nil or statics == nil or world == nil then return nil end
	return statics:GetActorOfClass(world, class)
end

local function set(seconds)
	if interval == seconds then return end
	controller:SetActorTickInterval(seconds)
	interval = seconds
end

local function head_yaw()
	uevr.params.vr.get_pose(uevr.params.vr.get_hmd_index(), pose, turn)
	return math.deg(math.atan(2 * (turn.w * turn.y + turn.x * turn.z), 1 - 2 * (turn.y * turn.y + turn.x * turn.x)))
end

uevrUtils.registerPreEngineTickCallback(function()
	local now = os.clock()
	local want = Config.steadySun ~= false
	if controller == nil then
		if not want or now < next_search then return end
		next_search = now + SEARCH_S
	end
	pcall(function()
		if controller ~= nil and not uevrUtils.validate_object(controller) then forget() end
		if controller == nil then
			controller = find()
			if controller == nil then return end
			usual = controller:GetActorTickInterval()
			if usual == nil or usual <= 0 or usual > 1 then usual = USUAL_S end
			turned_at = now
		end
		if not want then
			set(usual)
			forget()
			return
		end

		local sun = controller.Sun
		if sun ~= nil then
			local s = sun.Intensity
			if strength ~= nil and s ~= strength and math.abs(s - strength) > CHANGING * math.max(s, strength, 1) then usual_until = now + CHANGING_S end
			if s ~= strength then turned_at, due = now, false end
			strength = s
		end
		if now < usual_until then set(usual) return end

		local yaw, turning = head_yaw(), false
		if yaw ~= nil and last_yaw ~= nil and now > last_at then
			local by = math.abs((yaw - last_yaw + 180) % 360 - 180)
			turning = by / (now - last_at) > TURNING and now - last_at < 0.1
		end
		last_yaw, last_at = yaw, now
		if turning and now - turned_at > SOONEST_S then due = true end
		set(due and 0.001 or SELDOM_S) -- until it has turned
	end)
end)

uevrUtils.registerPreLevelChangeCallback(forget)
uevr.sdk.callbacks.on_script_reset(function()
	pcall(function() if controller ~= nil and uevrUtils.validate_object(controller) and usual ~= nil then controller:SetActorTickInterval(usual) end end)
end)

return M
