-- Loading the world in smaller bites while walking.
--
-- The game adds new parts of the world, and takes old ones away, for up to 3 ms at a time each, plus up to 8 ms of cleaning up.
-- That is made for 60 frames a second. At 90 a frame has 11 ms for everything, and such a bite makes it late. Measured on
-- 2026-12-25 on a 400 m trip at 20 m/s: frames whose main thread needs over 10 ms, about 97 in 15000 before and 29 after.
-- Only while someone walks about: loading screens, and the first seconds after a load or a journey, keep the game's own limits, so
-- that the surroundings are there as soon as before.
local Config = require("Config.CONFIG")

local M = {}

M.EVERY_S = 1      -- the game may set them again
M.SETTLE_S = 10    -- after appearing somewhere
M.JUMP_CM = 10000  -- further than this between two looks is no walk
M.LIMITS = {  -- a frame; milliseconds where nothing else is said
	["s.AsyncLoadingTimeLimit"] = 1,
	["s.LevelStreamingActorsUpdateTimeLimit"] = 1,
	["s.UnregisterComponentsTimeLimit"] = 1,
	["gsc.GC.SoftCeilingMaxPurgeMsPerFrame"] = 3, -- the game's own limit per second (180 ms) is still reached
	["mg.MaxClothActorCreationRequests"] = 1,     -- pieces of clothing a frame that start to move with the wind
	["r.VT.MaxReleasedPerFrame"] = 1,             -- streamed ground textures no longer needed. Each one searches all pages: all at once took up to 10 ms
}
local NO_LIMIT_AT_ZERO = { ["r.VT.MaxReleasedPerFrame"] = true }

local usual = {} -- name -> the game's own value
local next_look = 0
local who, x, y, since

local function setting(name)
	local manager = uevr.api:get_console_manager()
	return manager and manager:find_variable(name) or nil
end

function M.restore()
	for name, value in pairs(usual) do
		local v = setting(name)
		if v ~= nil then v:set_float(value) end
	end
	usual = {}
end

function M.apply()
	for name, limit in pairs(M.LIMITS) do
		local v = setting(name)
		local is = v and v:get_float()
		if is and (is > limit or (is == 0 and NO_LIMIT_AT_ZERO[name])) then
			usual[name] = is
			v:set_float(limit)
		end
	end
end

-- True while the character has been walking about for a while.
function M.settled(now)
	local pawn = uevr.api:get_local_pawn(0)
	if pawn == nil or pawn.CharacterMovement == nil then who = nil return false end
	local at, id = pawn:K2_GetActorLocation(), pawn:get_address()
	if id ~= who or math.abs(at.X - x) > M.JUMP_CM or math.abs(at.Y - y) > M.JUMP_CM then since = now end
	who, x, y = id, at.X, at.Y
	return now - since >= M.SETTLE_S
end

uevr.sdk.callbacks.on_pre_engine_tick(function()
	local now = os.clock()
	if now < next_look then return end
	next_look = now + M.EVERY_S
	pcall(function()
		if Config.smallLoadingBites ~= false and M.settled(now) then M.apply() else M.restore() end
	end)
end)

uevr.sdk.callbacks.on_script_reset(function() pcall(M.restore) end)

return M
