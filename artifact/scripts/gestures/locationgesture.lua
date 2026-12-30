local utils = require("common.utils")
local GestureBase = require("gestures.gesturebase")
local motionControllers = require("gestures.motioncontrollergestures")
local bodyFrame = require("stalker2.body_frame")

-- With the body shown (IK Arms) also the position relative to it, per region: gesture.onBody.chest / .hips (else nil)
local function updateBodyLocation(gesture, hand)
    local frame = bodyFrame.get()
    if frame == nil then
        gesture.onBody = nil
        return
    end
    local x, y, z = bodyFrame.toLocal(frame, "chest", hand.x, hand.y, hand.z)
    gesture.onBody = { chest = { x = x, y = y, z = z }, hips = { x = x, y = y, z = z + frame.chest - frame.hips } }
end

-- Base Location Gesture class
local LocationGestureBase = GestureBase:new({
    name = "Location Gesture Base",
    location = Vector3f.new(0, 0, 0),
    rotation = Vector3f.new(0, 0, 0),
    weaponLocation = Vector3f.new(0, 0, 0)
})

function LocationGestureBase:new(config)
    config = config or {}
    config.location = Vector3f.new(0, 0, 0)
    config.rotation = Vector3f.new(0, 0, 0)
    config.weaponLocation = Vector3f.new(0, 0, 0)
    config.kismet_math_library = utils.find_static_class("Class /Script/Engine.KismetMathLibrary")
    local instance = GestureBase.new(self, config)
    return instance
end

-- Where a hand is as seen from the head: turned with the head's yaw only. Also kept as plain numbers for the zones.
local function placeFromHead(self, hand, hmd)
    local h, c = hand.location, hmd.location
    local angle = -hmd.rotation.y / 180 * math.pi
    local cos, sin = math.cos(angle), math.sin(angle)
    local dx, dy = h.x - c.x, h.y - c.y
    local x, y, z = dx * cos - dy * sin, dx * sin + dy * cos, h.z - c.z
    self.px, self.py, self.pz = x, y, z
    local at = self.location
    at.x, at.y, at.z = x, y, z
end

-- Where one hand is as seen from the other one, turned with it (what Quat_RotateVector gives with the inverse of
-- Conv_RotatorToQuaternion, without three calls into the game).
local function placeFromHand(self, hand, other)
    local h, c, r = hand.location, other.location, other.rotation
    local dx, dy, dz = h.x - c.x, h.y - c.y, h.z - c.z
    local pitch, yaw, roll = math.rad(r.x), math.rad(r.y), math.rad(r.z)
    local sp, cp, sy, cy, sr, cr = math.sin(pitch), math.cos(pitch), math.sin(yaw), math.cos(yaw), math.sin(roll), math.cos(roll)
    local x = dx * (cp * cy) + dy * (cp * sy) + dz * sp
    local y = dx * (sr * sp * cy - cr * sy) + dy * (sr * sp * sy + cr * cy) - dz * (sr * cp)
    local z = -dx * (cr * sp * cy + sr * sy) + dy * (cy * sr - cr * sp * sy) + dz * (cr * cp)
    self.px, self.py, self.pz = x, y, z
    self.weaponLocation = Vector3f.new(x, y, z)
end

-- Left Hand Location Gesture
local LeftHandLocationGesture = LocationGestureBase:new({
    name = "Left Hand Location",
    leftHand = nil,
    hmd = nil
})

function LeftHandLocationGesture:new(config)
    config = config or {}
    -- Populate dependencies from fields
    config.leftHand = motionControllers.LeftMotionControllerGesture
    config.hmd = motionControllers.HMDGesture

    local instance = GestureBase.new(self, config)
    instance:AddDependency(instance.leftHand)
    instance:AddDependency(instance.hmd)
    return instance
end

function LeftHandLocationGesture:EvaluateInternal(context)
    if not self.leftHand or not self.hmd then
        return false
    end

    placeFromHead(self, self.leftHand, self.hmd)
    updateBodyLocation(self, self.leftHand.location)
    
    return true
end

-- Right Hand Location Gesture
local RightHandLocationGesture = LocationGestureBase:new({
    name = "Right Hand Location",
    rightHand = nil,
    hmd = nil
})

function RightHandLocationGesture:new(config)
    config = config or {}
    config.rightHand = motionControllers.RightMotionControllerGesture
    config.hmd = motionControllers.HMDGesture

    local instance = GestureBase.new(self, config)
    instance:AddDependency(instance.rightHand)
    instance:AddDependency(instance.hmd)
    return instance
end

function RightHandLocationGesture:EvaluateInternal(context)
    if not self.rightHand or not self.hmd then
        return false
    end

    placeFromHead(self, self.rightHand, self.hmd)
    updateBodyLocation(self, self.rightHand.location)
    
    return true
end

-- Left Hand Weapon Location Gesture
local LeftHandRelativeToRightLocationGesture = LocationGestureBase:new({
    name = "Left Hand Weapon Location",
    leftHand = nil,
    rightHand = nil,
    weaponLocation = Vector3f.new(0, 0, 0)
})

function LeftHandRelativeToRightLocationGesture:new(config)
    config = config or {}
    -- Populate dependencies from fields
    config.leftHand = motionControllers.LeftMotionControllerGesture
    config.rightHand = motionControllers.RightMotionControllerGesture
    local instance = GestureBase.new(self, config)
    instance:AddDependency(instance.leftHand)
    instance:AddDependency(instance.rightHand)
    return instance
end

function LeftHandRelativeToRightLocationGesture:EvaluateInternal(context)
    if not self.leftHand or not self.rightHand or
       not self.leftHand.isActive or not self.rightHand.isActive then
        return false
    end

    placeFromHand(self, self.leftHand, self.rightHand)
    return true
end

-- Right Hand Weapon Location Gesture
local RightHandRelativeToLeftLocationGesture = LocationGestureBase:new({
    name = "Right Hand Weapon Location",
    rightHand = nil,
    leftHand = nil,
    weaponLocation = Vector3f.new(0, 0, 0)
})

function RightHandRelativeToLeftLocationGesture:new(config)
    config = config or {}
    -- Populate dependencies from fields
    config.leftHand = motionControllers.LeftMotionControllerGesture
    config.rightHand = motionControllers.RightMotionControllerGesture
    local instance = GestureBase.new(self, config)
    instance:AddDependency(instance.leftHand)
    instance:AddDependency(instance.rightHand)
    return instance
end

function RightHandRelativeToLeftLocationGesture:EvaluateInternal(context)
    if not self.rightHand or not self.leftHand then
        return false
    end

    placeFromHand(self, self.rightHand, self.leftHand)
    return true
end

local LeftHand = LeftHandLocationGesture:new()
local RightHand = RightHandLocationGesture:new()
local LeftHandRelativeToRight = LeftHandRelativeToRightLocationGesture:new()
local RightHandRelativeToLeft = RightHandRelativeToLeftLocationGesture:new()

return {
    LeftHand = LeftHand,
    RightHand = RightHand,
    LeftHandRelativeToRightLocationGesture = LeftHandRelativeToRight,
    RightHandRelativeToLeftLocationGesture = RightHandRelativeToLeft
}