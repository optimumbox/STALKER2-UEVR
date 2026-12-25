-- People nobody can see do less work.
--
-- In a town about 40 people run their full update every frame, although most stand behind walls or behind you. For those not drawn
-- for a while (shadows count as drawn) and not close by, walking is updated 20 times a second and their hair not at all. The first
-- look at them puts everything back. Anyone in view keeps every frame, at any distance.
--
-- The list of people is fetched anew each time and nothing of theirs is kept: the game removes people whenever it likes, and
-- touching one that is gone can stop the game.
local Config = require("Config.CONFIG")

local M = {}

M.EVERY_S = 0.05     -- how soon someone who comes into view is back to normal
M.UNSEEN_S = 0.5     -- not drawn for this long
M.NEAR_CM = 1500     -- closer people always stay as they are: they can touch you
M.WALK_S = 0.05
M.PER_LOOK = 2       -- how many are slowed at a time, so that turning around costs nothing

local slowed = {}    -- address of the person -> addresses of the hair parts switched off
local next_look = 0
local character, groom, statics

local function lookup()
	if character ~= nil then return groom ~= nil and statics ~= nil end
	character = uevr.api:find_uobject("Class /Script/Engine.Character")
	groom = uevr.api:find_uobject("Class /Script/HairStrandsCore.GroomComponent")
	local class = uevr.api:find_uobject("Class /Script/Engine.GameplayStatics")
	statics = class and class:get_class_default_object() or nil
	return groom ~= nil and statics ~= nil
end

function M.slow(person)
	person.CharacterMovement:SetComponentTickIntervalAndCooldown(M.WALK_S)
	local off = {}
	for _, hair in ipairs(person:K2_GetComponentsByClass(groom) or {}) do
		if hair:IsComponentTickEnabled() then
			hair:SetComponentTickEnabled(false)
			off[hair:get_address()] = true
		end
	end
	return off
end

function M.normal(person, off)
	person.CharacterMovement:SetComponentTickIntervalAndCooldown(0)
	for _, hair in ipairs(person:K2_GetComponentsByClass(groom) or {}) do
		if off[hair:get_address()] then hair:SetComponentTickEnabled(true) end
	end
end

function M.look(all_normal)
	if not lookup() then return end
	local me = uevr.api:get_local_pawn(0)
	if me == nil then slowed = {} return end
	local people = {}
	statics:GetAllActorsOfClass(me, character, people)
	local here, left = {}, M.PER_LOOK
	for _, person in ipairs(people) do
		if person ~= me then
			local id = person:get_address()
			local off = slowed[id]
			pcall(function()
				if person.CharacterMovement == nil or person.Mesh == nil then return end
				local seen = all_normal or person.Mesh:WasRecentlyRendered(M.UNSEEN_S) or person:GetDistanceTo(me) < M.NEAR_CM
				if seen and off then
					M.normal(person, off)
					off = nil
				elseif not seen and not off and left > 0 then
					left = left - 1
					off = M.slow(person)
				end
			end)
			here[id] = off
		end
	end
	slowed = here
end

function M.count()
	local n = 0
	for _ in pairs(slowed) do n = n + 1 end
	return n
end

uevr.sdk.callbacks.on_pre_engine_tick(function()
	local now = os.clock()
	if now < next_look then return end
	next_look = now + M.EVERY_S
	if Config.easyUnseenPeople == false then
		if next(slowed) ~= nil then pcall(M.look, true) end
		return
	end
	pcall(M.look, false)
end)

uevr.sdk.callbacks.on_script_reset(function() pcall(M.look, true) end)

return M
