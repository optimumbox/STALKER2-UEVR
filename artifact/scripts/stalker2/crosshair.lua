-- Hides the game's crosshair (Config.hideCrosshair): in VR the gun is aimed by its own sights.
--
-- The HUD's Crosshair (W_Crosshair_C, a UCrosshairWidgetSwitcher) holds every kind of it: cross, circle, arc, point. Only its render
-- opacity is changed: the game shows, hides and animates it by other means. The point for things to pick up or use is another
-- widget and stays. The game's own ShowCrosshair setting is not touched.
local uevrUtils = require("libs/uevr_utils")
local Config = require("Config.CONFIG")

local M = {}

local EVERY_S = 0.5         -- the known widget is looked at
local SEARCH_S = 2.0        -- a new HUD (level load) is looked for
local next_at, search_at = 0, 0
local widget, class, library, hidden = nil, nil, nil, false

local function find()
	class = class or uevr.api:find_uobject("Class /Script/Stalker2.CrosshairWidgetSwitcher")
	library = library or uevr.api:find_uobject("Class /Script/UMG.WidgetBlueprintLibrary"):get_class_default_object()
	local world = uevrUtils.get_world()
	if class == nil or library == nil or world == nil then return nil end
	local found = {}
	library:GetAllWidgetsOfClass(world, found, class, false)
	return found[1]
end

uevrUtils.registerPreEngineTickCallback(function()
	local now = os.clock()
	if now < next_at then return end
	next_at = now + EVERY_S
	local want = Config.hideCrosshair ~= false
	if not want and not hidden then return end
	pcall(function()
		if widget ~= nil and not uevrUtils.validate_object(widget) then widget, hidden = nil, false end
		if widget == nil then
			if not want or now < search_at then return end
			search_at = now + SEARCH_S
			widget = find()
			if widget == nil then return end
		end
		if want then
			if widget:GetRenderOpacity() ~= 0 then widget:SetRenderOpacity(0.0) end
		else
			widget:SetRenderOpacity(1.0)
		end
		hidden = want
	end)
end)

uevrUtils.registerPreLevelChangeCallback(function() widget, hidden = nil, false end)

return M
