require("Config.CONFIG")
local GestureBase = require("gestures.gesturebase")

-- Base Body Zone Gesture class
local BodyZoneGesture = GestureBase:new({
    name = "Body Zone Gesture Base",
    locationGesture = nil,
    
    -- Zone boundaries
    minX = 0,
    maxX = 0,
    minY = 0,
    maxY = 0,
    minZ = 0,
    maxZ = 0
})

function BodyZoneGesture:new(config)
    config = config or {}
    -- Populate dependencies from fields
    if not config.locationGesture then
        error("locationGesture is required for BodyZoneGesture")
    end
    local instance = GestureBase.new(self, config)
    instance:AddDependency(instance.locationGesture)
    return instance
end

function BodyZoneGesture:EvaluateInternal(context)
    local from = self.locationGesture
    if not from or not from.isActive then
        return false
    end

    -- plain numbers where the location gesture offers them: reading them from a vector is a call each
    local x, y, z = from.px, from.py, from.pz
    if x == nil then
        local at = from.location
        x, y, z = at.x, at.y, at.z
    end

    return x >= self.minX and x <= self.maxX and
           y >= self.minY and y <= self.maxY and
           z >= self.minZ and z <= self.maxZ
end

-- Base Weapon Zone Gesture class
local WeaponZoneGesture = GestureBase:new({
    name = "Weapon Zone Gesture Base",
    weaponLocationGesture = nil,
    
    -- Zone boundaries
    minX = 0,
    maxX = 0,
    minY = 0,
    maxY = 0,
    minZ = 0,
    maxZ = 0
})

function WeaponZoneGesture:new(config)
    config = config or {}
    if not config.weaponLocationGesture then
        error("weaponLocationGesture is required for WeaponZoneGesture")
    end
    local instance = GestureBase.new(self, config)
    instance:AddDependency(instance.weaponLocationGesture) -- Ensure weaponLocationGesture is a dependency
    return instance
end

function WeaponZoneGesture:EvaluateInternal(context)
    local from = self.weaponLocationGesture
    if not from or not from.isActive then
        return false
    end

    -- plain numbers where the location gesture offers them: reading them from a vector is a call each
    local x, y, z = from.px, from.py, from.pz
    if x == nil then
        local at = from.weaponLocation
        x, y, z = at.x, at.y, at.z
    end

    return x >= self.minX and x <= self.maxX and
           y >= self.minY and y <= self.maxY and
           z >= self.minZ and z <= self.maxZ
end

return {
    BodyZoneGesture = BodyZoneGesture,
    WeaponZoneGesture = WeaponZoneGesture
}