-- Run from the repository's root: lua tests/box_touch_test.lua
-- The hand box against the magazine box (stalker2/mag_reload.lua), compared with points tried all over both.
package.path = "artifact/scripts/?.lua;" .. package.path
local source = assert(io.open("artifact/scripts/stalker2/mag_reload.lua")):read("a")
local touch = assert(load("local M = {}\n" .. assert(source:match("function M%.orientedBoxesTouch.-\nend\n")) .. "return M.orientedBoxesTouch"))()

local function turned(y, p, r)
	local cy, sy, cp, sp, cr, sr = math.cos(y), math.sin(y), math.cos(p), math.sin(p), math.cos(r), math.sin(r)
	return { { cp * cy, cp * sy, sp }, { sr * sp * cy - cr * sy, sr * sp * sy + cr * cy, -sr * cp }, { -(cr * sp * cy + sr * sy), cy * sr - cr * sp * sy, cr * cp } }
end
local straight = turned(0, 0, 0)
local one = { 1, 1, 1 }
assert(touch({ 0, 0, 0 }, straight, one, straight, one), "in the same place")
assert(touch({ 1.99, 0, 0 }, straight, one, straight, one) and not touch({ 2.01, 0, 0 }, straight, one, straight, one), "side by side")
assert(touch({ 2.4, 0, 0 }, straight, one, turned(math.pi / 4, 0, 0), one) and not touch({ 2.42, 0, 0 }, straight, one, turned(math.pi / 4, 0, 0), one), "a corner")

math.randomseed(5)
local N, both, wrong = 10, 0, 0
local function any(range) return (math.random() * 2 - 1) * range end
for _ = 1, 1500 do
	local a, b = turned(any(3), any(1.5), any(3)), turned(any(3), any(1.5), any(3))
	local ha, hb, d = { 5.4, 3.5, 4.8 }, { 9.6, 6.4, 16 }, { any(20), any(20), any(20) }
	local says, seen = touch(d, a, ha, b, hb), false
	for i = 0, N do for j = 0, N do for k = 0, N do
		local x, y, z = (i / N * 2 - 1) * ha[1], (j / N * 2 - 1) * ha[2], (k / N * 2 - 1) * ha[3]
		local w = {}
		for c = 1, 3 do w[c] = a[1][c] * x + a[2][c] * y + a[3][c] * z - d[c] end
		local inside = true
		for c = 1, 3 do inside = inside and math.abs(w[1] * b[c][1] + w[2] * b[c][2] + w[3] * b[c][3]) <= hb[c] end
		seen = seen or inside
	end end end
	if seen then both = both + 1; assert(says, "they touch, but it says no") elseif says then wrong = wrong + 1 end
end
assert(both > 300 and wrong < both * 0.15, "says yes too often: " .. wrong .. " of " .. both) -- edges that only just meet fall between the points
print("box touch: ok, " .. both .. " touching, " .. wrong .. " just at the edge")
