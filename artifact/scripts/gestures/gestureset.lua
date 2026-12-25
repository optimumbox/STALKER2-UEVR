--[[
    GestureSet.lua
    Manages a collection of gestures in a graph structure
]]--

local GestureBase = require("gestures.gesturebase")

local GestureSet = {
    -- Collection of root/top-level gestures
    rootGestures = {},
    
    -- Whether the controller has been initialized
    initialized = false,
}

-- Initialize the controller with a list of root gestures
function GestureSet:Init()
    --TODO
    return self
end

-- Reset all gestures to their default state
function GestureSet:Reset()
    -- Reset all gestures (both top-level and dependencies)
    local visited = {}
    for _, gesture in ipairs(self.rootGestures) do
        self:ResetGesture(gesture, visited)
    end
    return self
end

-- Helper function to reset a gesture and its dependencies
function GestureSet:ResetGesture(gesture, visited)
    if not gesture or visited[gesture.id] then
        return
    end
    
    visited[gesture.id] = true
    
    -- Reset dependencies first
    for _, dep in ipairs(gesture.dependencies or {}) do
        if dep then
            self:ResetGesture(dep, visited)
        end
    end
    gesture:Reset()
end

-- Appends a gesture after everything it depends on, each only once (the order of GestureBase:Update).
local function append(gesture, visited, order)
    if visited[gesture.id] then return end
    visited[gesture.id] = true
    for _, dep in ipairs(gesture.dependencies) do
        if dep then append(dep, visited, order) end
    end
    order[#order + 1] = gesture
end

-- Update all gestures in the graph (depth-first). The walk through the graph is done once and its order kept:
-- walking it every frame visited shared dependencies again and again, only to find them done already.
function GestureSet:Update(context)
    local roots, version = self.rootGestures, GestureBase.GraphVersion()
    if self._order == nil or self._orderRoots ~= roots or self._orderCount ~= #roots or self._orderVersion ~= version then
        local order, visited = {}, {}
        for _, gesture in ipairs(roots) do
            if gesture then append(gesture, visited, order) end
        end
        -- Nearly all use GestureBase:Evaluate, which is done in the loop below without the extra call.
        local own = {}
        for i, gesture in ipairs(order) do own[i] = gesture.Evaluate ~= GestureBase.Evaluate end
        self._order, self._orderRoots, self._orderCount, self._orderVersion, self._ownEvaluate = order, roots, #roots, version, own
    end

    local order, own = self._order, self._ownEvaluate
    for i = 1, #order do
        local gesture = order[i]
        if own[i] then
            gesture:Evaluate(context)
        else
            gesture.wasActive = gesture.isActive
            gesture.isActive = gesture:EvaluateInternal(context)
        end
        local execute = gesture.executionCallBack
        if execute then execute(gesture, context) end
    end

    return self
end

-- Create a new instance of the controller
function GestureSet:new(config)
    config = config or {}
    setmetatable(config, self)
    self.__index = self
    return config
end

return GestureSet