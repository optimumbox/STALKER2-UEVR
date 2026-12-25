-- Run from the repository's root: lua tests/gesture_order_test.lua
-- GestureSet runs every gesture once, after what it depends on, in the order the nested GestureBase:Update gives.
package.path = "artifact/scripts/?.lua;" .. package.path
local lu = {}
function lu.assertEquals(a, b) if a ~= b then error("got " .. tostring(a) .. "\nnot " .. tostring(b), 2) end end
function lu.assertTrue(v) lu.assertEquals(v, true) end
function lu.assertFalse(v) lu.assertEquals(v, false) end
local GestureBase = require("gestures.gesturebase")
local GestureSet = require("gestures.gestureset")

TestGestureOrder = {}

local function graph(seed)
    math.randomseed(seed)
    local ran, all = {}, {}
    for i = 1, 40 do
        local g = GestureBase:new({name = "g" .. i})
        g.EvaluateInternal = function() ran[#ran + 1] = "e" .. i return math.fmod(i, 2) == 0 end
        if i % 3 == 0 then g:SetExecutionCallback(function(self, context) ran[#ran + 1] = "x" .. i .. context.tag end) end
        for _ = 1, math.random(0, 3) do if i > 1 then g:AddDependency(all[math.random(1, i - 1)]) end end
        all[i] = g
    end
    local roots = {}
    for _ = 1, 12 do roots[#roots + 1] = all[math.random(1, 40)] end
    return ran, all, roots
end

local function nested(roots, context)
    local visited = {}
    for _, g in ipairs(roots) do g:Update(visited, context) end
end

local function taken(ran)
    local text = table.concat(ran, " ")
    for i = #ran, 1, -1 do ran[i] = nil end
    return text
end

function TestGestureOrder:testSameOrderAsTheNestedWalk()
    for seed = 1, 200 do
        local ran, all, roots = graph(seed)
        local set, context = GestureSet:new({rootGestures = roots}), {tag = "!"}
        nested(roots, context)
        local expected = taken(ran)
        for _ = 1, 2 do set:Update(context) lu.assertEquals(taken(ran), expected) end

        -- A later dependency and a later root are noticed.
        local extra = GestureBase:new({})
        extra.EvaluateInternal = function() ran[#ran + 1] = "extra" return true end
        roots[1]:AddDependency(extra)
        roots[#roots + 1] = all[1]
        nested(roots, context)
        expected = taken(ran)
        set:Update(context)
        lu.assertEquals(taken(ran), expected)
        lu.assertTrue(expected:find("extra") ~= nil)
    end
end

function TestGestureOrder:testTransitionsSurvive()
    local active = false
    local g = GestureBase:new({})
    g.EvaluateInternal = function() return active end
    local set = GestureSet:new({rootGestures = {g}})
    active = true set:Update({}) lu.assertTrue(g:JustActivated())
    set:Update({}) lu.assertFalse(g:JustActivated())
    active = false set:Update({}) lu.assertTrue(g:JustDeactivated())
end

TestGestureOrder:testSameOrderAsTheNestedWalk()
TestGestureOrder:testTransitionsSurvive()
print("gesture order: all passed")
