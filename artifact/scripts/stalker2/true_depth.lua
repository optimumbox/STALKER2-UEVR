-- The game's own arms and what they hold (tablet, food, bandages, story items) at their true depth (2026-12-25).
-- Their materials pull them towards the camera ("ForegroundFOVEnabled"), so the depth picture lies about how far they
-- are. The frame warp works by depth: it put the other eye's tablet beside this eye's, and one saw two. The mod's own
-- hands, the gun and the detector had been given their true depth before; this does the same for the rest.
-- While the game plays an animation everything is looked at every tick (the item is made anew each time), otherwise
-- twice a second.
local uevrUtils = require("libs/uevr_utils")

local PARAM = "ForegroundFOVEnabled"
local IDLE_TICKS = 45
local MAX_DEPTH = 6

local playing = false
local tick = 0
local done = {}     -- component address -> its first material when treated
local paramName = nil

local function alive(object)
	return object ~= nil and UEVR_UObjectHook.exists(object)
end

local function treat(component, thorough)
	if component.GetMaterial == nil then return end
	local address = component:get_address()
	local first = component:GetMaterial(0)
	if first == nil then return end
	-- A copy the game makes itself starts at its own value again.
	if not thorough and done[address] == first:get_address() then
		paramName = paramName or uevrUtils.fname_from_string(PARAM)
		if first.K2_GetScalarParameterValue == nil or first:K2_GetScalarParameterValue(paramName) == 0.0 then return end
	end
	uevrUtils.fixMeshFOV(component, PARAM, 0.0, false, false, false)
	first = component:GetMaterial(0)
	done[address] = first and first:get_address() or nil
end

local function walk(component, thorough, depth)
	treat(component, thorough)
	if depth >= MAX_DEPTH then return end
	local children = component.AttachChildren
	if children == nil then return end
	for _, child in ipairs(children) do
		-- The gun with its parts is Entry.lua's (applyForegroundFOVFixExperiment).
		if alive(child) and not child:get_fname():to_string():find("WeaponInHands", 1, true) then walk(child, thorough, depth + 1) end
	end
end

uevrUtils.registerMontageChangeCallback(function(montage)
	playing = montage ~= nil
	tick = 0
end)

uevr.sdk.callbacks.on_pre_engine_tick(function()
	tick = tick + 1
	if not playing and tick % IDLE_TICKS ~= 0 then return end
	pcall(function()
		local pawn = uevr.api:get_local_pawn(0)
		local body = pawn and pawn.Mesh
		if not alive(body) then done = {} return end
		walk(body, playing and tick == 1, 0) -- all materials once when an animation starts
		if playing then -- the other hand's item can hang on the mod's own hand instead
			local items = pawn.ItemAppearanceComponent
			local second = items and items.SecondaryItemInHands
			if alive(second) then walk(second, tick == 1, 0) end
		end
	end)
end)

uevr.sdk.callbacks.on_script_reset(function() done = {} end)
