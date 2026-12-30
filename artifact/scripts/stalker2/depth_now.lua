-- depth_now.lua
-- The game's first-person materials are drawn with their own field of view and depth (ForegroundFOVEnabled = 1). Entry.lua
-- takes that away when a weapon is equipped and every 30 ticks after it; whatever came onto the gun in between (skin
-- pieces, magazines, sights) was seen at the wrong depth until then. Here the gun and what hangs on it are compared once a
-- frame, before it is drawn, and Entry.lua's fix is run at once when something is new. The 30 tick pass stays: it also
-- finds what the game has written back.
-- (The game's own arms and what they hold are stalker2/true_depth.lua's.)
require("Config.CONFIG")
local uevrUtils = require("libs/uevr_utils")

local M = {}

local AGAIN = { [2] = true, [10] = true } -- frames after a change: materials the game sets a little later

local apply = nil
local last, count = {}, 0   -- addresses: gun, its mesh, its children (compared only, never used as objects)
local sinceChange = nil     -- frames

local function look()
    local pawn = uevr.api:get_local_pawn(0)
    local items = pawn ~= nil and pawn.ItemAppearanceComponent or nil
    local gun = items ~= nil and items.WeaponMeshInHands or nil
    local mesh = gun ~= nil and gun.SkeletalMesh or nil
    if mesh == nil then count, sinceChange = 0, nil return nil end
    local n, changed = 2, false
    local function note(i, object)
        local a = object:get_address()
        if last[i] ~= a then last[i], changed = a, true end
    end
    note(1, gun)
    note(2, mesh)
    for _, child in ipairs(gun.AttachChildren or {}) do
        n = n + 1
        note(n, child)
    end
    if n ~= count then
        changed = changed or n > count -- (something taken off needs nothing)
        count = n
    end
    return gun, changed
end

-- fix(gun): Entry.lua's pass over gun, parts and hands
function M.start(fix)
    apply = fix
    -- once per frame, by the first eye that is asked for (not eye 0: with alternating eyes that is every other frame)
    local done = false
    uevrUtils.registerPreEngineTickCallback(function() done = false end)
    uevrUtils.registerPostCalculateStereoViewCallback(function(device, view_index)
        if done then return end
        done = true
        local ok, gun, changed = pcall(look)
        if not ok or gun == nil then return end
        if changed then sinceChange = 0 elseif sinceChange ~= nil then sinceChange = sinceChange + 1 end
        if changed or AGAIN[sinceChange] then pcall(apply, gun) end
        if sinceChange ~= nil and sinceChange > 10 then sinceChange = nil end
    end)
end

return M
