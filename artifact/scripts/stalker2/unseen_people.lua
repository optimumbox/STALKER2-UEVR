-- People nobody can see do less work.
--
-- In a town about 40 people run their full update every frame, although most stand behind walls or behind you. For those not drawn
-- for a while (shadows count as drawn) and not close by, walking and the body with all its parts (face, clothes, weapon) are updated
-- 20 times a second and their hair not at all. An update after a longer time covers that time, so nothing they do runs slower. The
-- first look at them puts everything back. Anyone in view keeps every frame, at any distance.
--
-- The list of people is fetched anew each time and nothing of theirs is kept: the game removes people whenever it likes, and
-- touching one that is gone can stop the game.
local Config = require("Config.CONFIG")

local M = {}

M.EVERY_S = 0.05     -- how soon someone who comes into view is back to normal
M.UNSEEN_S = 0.5     -- not drawn for this long
M.NEAR_CM = 1500     -- closer people always stay as they are: they can touch you
M.WALK_S = 0.05
M.BODY_S = 0.05      -- 0: bodies as the game does it
M.PER_LOOK = 2       -- how many are slowed at a time, so that turning around costs nothing
M.OTHERS_EVERY = 4   -- those who run normally are only looked at every so many looks: nobody waits for being slowed

local slowed = {}    -- address of the person -> { hair = addresses of the parts switched off, body = address of the part -> its own interval }
local next_look = 0
local looks = 0
local more = true     -- the last look at everyone left some to be slowed
local character, groom, statics, mesh

local function lookup()
	if character ~= nil then return groom ~= nil and statics ~= nil end
	character = uevr.api:find_uobject("Class /Script/Engine.Character")
	groom = uevr.api:find_uobject("Class /Script/HairStrandsCore.GroomComponent")
	mesh = uevr.api:find_uobject("Class /Script/Engine.SkeletalMeshComponent")
	local class = uevr.api:find_uobject("Class /Script/Engine.GameplayStatics")
	statics = class and class:get_class_default_object() or nil
	return groom ~= nil and statics ~= nil
end

function M.slow(person)
	local off = { hair = {}, body = {} }
	local walking = person.CharacterMovement
	local own_walk = walking:GetComponentTickInterval() or 0
	if own_walk < M.WALK_S then -- the game may already run a far one more slowly
		off.walk = own_walk
		walking:SetComponentTickIntervalAndCooldown(M.WALK_S)
	end
	for _, hair in ipairs(person:K2_GetComponentsByClass(groom) or {}) do
		if hair:IsComponentTickEnabled() then
			hair:SetComponentTickEnabled(false)
			off.hair[hair:get_address()] = true
		end
	end
	if mesh ~= nil and M.BODY_S > 0 then
		for _, part in ipairs(person:K2_GetComponentsByClass(mesh) or {}) do
			local own = part:GetComponentTickInterval()
			if own < M.BODY_S then
				part:SetComponentTickIntervalAndCooldown(M.BODY_S)
				off.body[part:get_address()] = own
			end
		end
	end
	return off
end

function M.normal(person, off)
	if off.walk ~= nil then person.CharacterMovement:SetComponentTickIntervalAndCooldown(off.walk) end
	if next(off.body) ~= nil then
		for _, part in ipairs(person:K2_GetComponentsByClass(mesh) or {}) do
			local own = off.body[part:get_address()]
			if own ~= nil then part:SetComponentTickIntervalAndCooldown(own) end
		end
	end
	if next(off.hair) == nil then return end
	for _, hair in ipairs(person:K2_GetComponentsByClass(groom) or {}) do
		if off.hair[hair:get_address()] then hair:SetComponentTickEnabled(true) end
	end
end

local function seen(person, me, body)
	return body:WasRecentlyRendered(M.UNSEEN_S) or person:GetDistanceTo(me) < M.NEAR_CM
end

local function check(person, me, off, all_normal, may_slow)
	local body = person.Mesh
	if body == nil then return off end
	if all_normal or seen(person, me, body) then
		if off then M.normal(person, off) end
		return nil
	end
	if not off and may_slow and person.CharacterMovement ~= nil then return M.slow(person) end
	return off
end

function M.look(all_normal)
	if not lookup() then return end
	local me = uevr.api:get_local_pawn(0)
	if me == nil then slowed = {} return end
	local people = {}
	statics:GetAllActorsOfClass(me, character, people)
	local here, left = {}, M.PER_LOOK
	looks = looks + 1
	local others = all_normal or more or looks % M.OTHERS_EVERY == 0
	local mine = me:get_address()
	for _, person in ipairs(people) do
		local id = person:get_address()
		local off = slowed[id]
		if (off or others) and id ~= mine then
			local ok, now_off = pcall(check, person, me, off, all_normal, left > 0)
			if not ok then now_off = off end
			if now_off and not off then left = left - 1 end
			here[id] = now_off
		end
	end
	if others then more = left == 0 end
	slowed = here
end

function M.count()
	local n = 0
	for _ in pairs(slowed) do n = n + 1 end
	return n
end

function M.statusText()
	if Config.easyUnseenPeople == false then return "off" end
	return string.format("%d people slowed", M.count())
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
