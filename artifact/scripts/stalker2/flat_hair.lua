-- People's hair as flat cards instead of single strands.
--
-- As soon as anyone with hair comes into view, the engine runs its whole strand system (visibility, voxels, deep shadows, lighting)
-- for that frame. Measured by the person at the stairs of the first house on 2026-12-24: 10.7 ms a frame with strands, 9.3 with
-- cards. The UEVR backend has since cut the strands' repeated work: about 10.0 against 9.2. The cards are the game's own, made
-- for its lower hair setting. Going back to strands shows only on people loaded afterwards: the game loads strands with a person.
local Config = require("Config.CONFIG")

local NAME = "r.HairStrands.Strands"
local EVERY_S = 1 -- the game sets it again when its settings are applied

local next_look, usual = 0, nil

local function setting()
	local manager = uevr.api:get_console_manager()
	return manager and manager:find_variable(NAME) or nil
end

local function restore()
	if usual == nil then return end
	local v = setting()
	if v ~= nil then v:set_int(usual) end
	usual = nil
end

uevr.sdk.callbacks.on_pre_engine_tick(function()
	local now = os.clock()
	if now < next_look then return end
	next_look = now + EVERY_S
	pcall(function()
		if Config.flatHair == false then restore() return end
		local v = setting()
		if v == nil then return end
		local is = v:get_int()
		if is ~= 0 then
			usual = is
			v:set_int(0)
		end
	end)
end)

uevr.sdk.callbacks.on_script_reset(function() pcall(restore) end)
