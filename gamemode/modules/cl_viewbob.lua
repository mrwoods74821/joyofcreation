local bobVertical = 0
local bobHorizontal = 0
local bobRoll = 0

local smoothAngles = Angle(0, 0, 0)
local zOffset = 0
local lastZ = 0
local menuWasOpen = true



local function GetViewBob(ply)
    if not JOC.Config.ViewbobEnabled then return 0, 0, 0 end
    
    local vel = ply:GetVelocity():Length()
    local maxSpeed = ply:GetWalkSpeed()
    local intensityPos = JOC.Config.ViewbobIntensityPos or 1
    local intensityAng = JOC.Config.ViewbobIntensityAng or 1
    local speed = JOC.Config.ViewbobSpeed or 1
    
    -- Normalize velocity
    local factor = math.Clamp(vel / maxSpeed, 0, 1)
    
    -- Time based on movement
    local t = RealTime() * 10 * speed
    
    -- Organic "Breathing" Noise (Overlapping waves)
    -- This persists when idle but scales slightly with movement
    local breathingFactor = 0.8 + (factor * 0.2)
    local noiseV = math.sin(t * 0.25) * 0.4 + math.sin(t * 0.5) * 0.2
    local noiseH = math.cos(t * 0.2) * 0.3 + math.sin(t * 0.45) * 0.2
    local noiseR = math.sin(t * 0.3) * 0.2

    -- Micro-tremors (High frequency, scales with movement + small idle baseline)
    local jitterScale = 0.02 + (factor * 0.05)
    local jitter = (math.random() - 0.5) * jitterScale

    -- Combine base movement bob with breathing and jitter
    local targetBobVertical = (math.sin(t) * factor + noiseV * breathingFactor + jitter) * intensityPos
    local targetBobHorizontal = (math.cos(t * 0.5) * factor + noiseH * breathingFactor + jitter) * intensityPos
    local targetBobRoll = (math.sin(t * 0.5) * factor + noiseR * breathingFactor) * intensityAng
    
    local smoothSpeed = 10 * RealFrameTime()
    bobVertical = Lerp(smoothSpeed, bobVertical, targetBobVertical)
    bobHorizontal = Lerp(smoothSpeed, bobHorizontal, targetBobHorizontal)
    bobRoll = Lerp(smoothSpeed, bobRoll, targetBobRoll)
    
    return bobVertical, bobHorizontal, bobRoll
end

hook.Add("CalcView", "JOC_CinematicView", function(ply, pos, angles, fov)
    if JOC.MainMenuOpen or (JOC and JOC.CreditsOpen) or JOC.PauseMenuOpen then 
        menuWasOpen = true
        return 
    end
    
    if menuWasOpen then
        print("[JOC] View Smoothing Initialized with angles: ", angles)
        smoothAngles = Angle(angles.p, angles.y, angles.r)
        menuWasOpen = false
    end

    if not ply:Alive() then return end
    if ply:GetNWBool("JOC_InJumpscare", false) then return end -- Disable during jumpscare
    
    local view = {}
    local finalPos = Vector(pos.x, pos.y, pos.z)
    local finalAng = Angle(angles.p, angles.y, angles.r)

    -- 1. Attach to Head Bone
    local headBone = ply:LookupBone("ValveBiped.Bip01_Head1")
    if headBone then
        -- Hide the head bone so we don't see inside it
        ply:ManipulateBoneScale(headBone, Vector(0, 0, 0))
        
        local bonePos, boneAng = ply:GetBonePosition(headBone)
        if bonePos then
            finalPos = bonePos
        end
    end

    -- 2. Stair Smoothing (Optional - but helps with bone jitter on stairs)
    if JOC.Config.StairSmoothingEnabled then
        if lastZ == 0 then lastZ = pos.z end
        local currentZ = pos.z
        local diff = currentZ - lastZ
        if math.abs(diff) > 0.1 and math.abs(diff) < 20 then
            zOffset = zOffset - diff
        end
        local stairSpeed = JOC.Config.StairSmoothingSpeed or 10
        zOffset = Lerp(RealFrameTime() * stairSpeed, zOffset, 0)
        finalPos.z = finalPos.z + zOffset
        lastZ = currentZ
    else
        lastZ = pos.z
    end

    -- 3. Mouse Smoothing (Angle Interpolation)
    if JOC.Config.ViewSmoothingEnabled then
        if smoothAngles:IsZero() then smoothAngles = Angle(angles.p, angles.y, angles.r) end
        local intensity = JOC.Config.ViewSmoothingIntensity or 5
        smoothAngles = LerpAngle(RealFrameTime() * intensity, smoothAngles, angles)
        finalAng = Angle(smoothAngles.p, smoothAngles.y, smoothAngles.r)
    end

    -- 4. Final View Assembly
    -- Offset forward and up slightly to escape the neck/shoulders
    view.origin = finalPos + (finalAng:Forward() * 5) + (finalAng:Up() * 2)
    view.angles = finalAng
    view.fov = fov
    view.drawviewer = true 
    
    return view
end)
