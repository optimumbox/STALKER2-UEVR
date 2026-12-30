-- Run from the repository's root: lua tests/gun_align_test.lua [folder of another version's scripts, to compare with]
-- Weapon Alignment: saved places keep their meaning, and both ways of setting them work.
local other = arg and arg[1]
local clock, saved = 0, 0
os.clock = function() return clock end
Vector3f = { new = function(x, y, z) return { x = x, y = y, z = z } end }
Vector4f = { new = function(...) return { ... } end }
XINPUT_GAMEPAD_A, XINPUT_GAMEPAD_B = 0x1000, 0x2000
uevr = { api = {}, sdk = { callbacks = setmetatable({}, { __index = function() return function() end end }) },
	params = { functions = {}, vr = setmetatable({}, { __index = function() return function() end end }), sdk = { callbacks = setmetatable({}, { __index = function() return function() end end }) } } }
local function load_from(folder)
	local config = { dominantHand = 1, gunAlign = { 0, 0, 0, 0, 0, 0 }, weaponProfiles = {}, requestSave = function() saved = saved + 1 end, save = function() saved = saved + 1 end }
	Config = config
	package.loaded["Config.CONFIG"], package.loaded["stalker2.gun_align"] = config, nil
	package.loaded["libs/uevr_utils"] = setmetatable({ vector = function(x, y, z) return { X = x, Y = y, Z = z } end, rotator = function(p, y, r) return { Pitch = p, Yaw = y, Roll = r } end },
		{ __index = function() return function() end end })
	local was = package.path
	package.path = folder .. "/?.lua;" .. was
	local M = require("stalker2.gun_align")
	package.path = was
	return M, config
end
local weapon = { get_address = function() return 7 end }
local function placed(M, config, name, all, own)
	config.gunAlign = all
	config.weaponProfiles[name] = own and { align = own } or {}
	M.setGun(name, false)
	local turned = { 1, 0, 0, 0 }
	local state = { set_rotation_offset = function(_, v) turned = v end }
	clock = clock + 0.011
	local x, y, z = M.apply(weapon, state, 1.5, -2.0, 6.0, 0.011)
	return { x, y, z, turned[1], turned[2], turned[3], turned[4] }
end
local function same(a, b, what) for i = 1, 7 do if math.abs(a[i] - b[i]) > 1e-9 then error(string.format("%s: number %d is %.6f, was %.6f", what, i, a[i], b[i])) end end end

local M, config = load_from("artifact/scripts")
same(placed(M, config, "a", { 0, 0, 0, 0, 0, 0 }), { 1.5, -2.0, 6.0, 1, 0, 0, 0 }, "nothing set")
local moved = placed(M, config, "b", { 2, 1, -3, 0, 0, 0 })
local plain = placed(M, config, "c", { 0, 0, 0, 0, 0, 0 })
assert(math.abs(moved[1] - plain[1]) + math.abs(moved[2] - plain[2]) + math.abs(moved[3] - plain[3]) > 5.9, "a place that was set does not move the gun")
assert(math.abs(placed(M, config, "d", { 0, 0, 0, 12, 0, 0 })[4]) < 0.9999, "a turn that was set does not turn the gun")
-- A change is seen at once, also in the same table (the sliders write into it).
local place = { 0, 0, 0, 0, 0, 0 }
local before = placed(M, config, "e", place); place[3] = 4; local after = placed(M, config, "e", place)
assert(math.abs(before[2] - after[2]) > 3.9, "a moved slider does nothing")
if other then
	local O, other_config = load_from(other)
	for i = 1, 200 do
		math.randomseed(i)
		local function r(n) return (math.random() * 2 - 1) * n end
		local all, own = { r(8), r(8), r(8), r(25), r(25), r(25) }, i % 2 == 0 and { r(8), r(8), r(8), r(25), r(25), r(25) } or nil
		Config = config; package.loaded["Config.CONFIG"] = config
		local a = placed(M, config, "gun" .. i, all, own)
		Config = other_config; package.loaded["Config.CONFIG"] = other_config
		same(a, placed(O, other_config, "gun" .. i, all, own), "place " .. i)
	end
	print("the same as the other version for 200 places")
end
print("gun align: all right")
