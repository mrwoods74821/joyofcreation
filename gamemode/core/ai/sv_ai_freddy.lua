-- Freddy Analysis & Logic
JOC = JOC or {}
JOC.AI = JOC.AI or {}
JOC.AI.Freddy = {}

-- NPC Class
JOC.AI.Freddy.Class = "npc_drg_ignited_freddy"

-- Sounds
JOC.AI.Freddy.LaughSounds = {
    "tjoc/animatronics/freddy/SFX_Office_FreddyLaugh_1.ogg",
    "tjoc/animatronics/freddy/SFX_Office_FreddyLaugh_2.ogg"
}

-- Movement Paths
JOC.AI.Freddy.Paths = {
    ["Left"] = {
        { pos = Vector(788.636780, -218.397781, 65.031250), ang = Angle(0, -170, 0) },
        { pos = Vector(576.020935, -304.226807, 65.031250), ang = Angle(0, 160, 0) },
        { pos = Vector(413.134644, -275.749573, 64.031250), ang = Angle(0, -180, 0) }
    },
    ["Right"] = {
        { pos = Vector(-148.491577, -821.581421, 65.031250), ang = Angle(0, 90, 0) },
        { pos = Vector(-151.959061, -512.111389, 65.031250), ang = Angle(0, 65, 0) },
        { pos = Vector(-155.744598, -275.469177, 65.031250), ang = Angle(0, 0, 0) }
    },
    ["Center"] = {
        { pos = Vector(136.890182, -730.449402, 64.031250), ang = Angle(0, 90, 0) },
        { pos = Vector(103.952934, -521.248962, 64.031250), ang = Angle(0, 60, 0) },
        { pos = Vector(122.020309, -418.368652, 64.031250), ang = Angle(0, 90, 0) }
    }
}

-- Camera Mapping
JOC.AI.Freddy.CameraMap = {
    ["Center"] = 0,
    ["Left"] = 1,
    ["Right"] = 2
}

-- Freddy only uses center-door pre-jumpscare threshold.
JOC.AI.Freddy.JumpscareThreshold = {
    pos = Vector(123.935226, -277.567322, 65.031250),
    ang = Angle(0, 90, 0)
}

local currentPathName = nil
local currentStage = 0
JOC.AI.Freddy.npcEnt = nil
local active = false

-- Networking
if SERVER then
    util.AddNetworkString("JOC_AI_Movement")
    util.AddNetworkString("JOC_Static_Effect")
end

-- Helper: Snap to Ground
local function SnapToGround(ent, pos)
    local tr = util.TraceLine({
        start = pos + Vector(0, 0, 50),
        endpos = pos - Vector(0, 0, 200),
        filter = ent,
        mask = MASK_SOLID
    })
    
    if tr.Hit then
        return tr.HitPos + Vector(0, 0, 1) -- Add a tiny bit of height to prevent sticking
    end
    return pos
end

local function GlideTo(ent, targetPos, targetAng, duration, callback)
    if not IsValid(ent) then return end
    local startPos = ent:GetPos()
    local startAng = ent:GetAngles()
    local startTime = CurTime()

    local hookID = "JOC_Freddy_Glide_" .. ent:EntIndex()
    hook.Add("Think", hookID, function()
        if not IsValid(ent) then
            hook.Remove("Think", hookID)
            return
        end

        local fraction = math.Clamp((CurTime() - startTime) / math.max(duration or 0.01, 0.01), 0, 1)
        local currentPos = LerpVector(fraction, startPos, targetPos)
        local currentAng = LerpAngle(fraction, startAng, targetAng)

        ent:SetPos(SnapToGround(ent, currentPos))
        ent:SetAngles(currentAng)

        if fraction >= 1 then
            hook.Remove("Think", hookID)
            if callback then callback() end
        end
    end)
end

-- Helper: Lockdown AI (Using DrGBase Official Method)
local function LockdownAI(ent)
    if not IsValid(ent) then return end
    
    -- Official DrGBase AI Pause
    if ent.SetAIDisabled then ent:SetAIDisabled(true) end
    
    -- Set flag to prevent entity script custom logic (like teleporting)
    ent.DRG_NoAI = true
    
    -- Store movement state for later restoration
    ent._JOC_OldMoveType = ent:GetMoveType()
    
    -- Immobilize physically - CRITICAL for freezing movement
    ent:SetMoveType( MOVETYPE_STEP )
    ent:SetNotSolid( true )
    ent:SetCollisionGroup( COLLISION_GROUP_DEBRIS )
    
    -- Animation Tick Hook (since BodyUpdate only runs while AI is active)
    local hookID = "JOC_Animate_" .. ent:EntIndex()
    ent.JOC_AnimHookID = hookID
    hook.Add("Think", hookID, function()
        if not IsValid(ent) then 
            hook.Remove("Think", hookID)
            return 
        end
        if ent.DRG_NoAI then
            ent:FrameAdvance()
        else
            hook.Remove("Think", hookID)
        end
    end)
    
    -- Prevent npc_drg_ignited_freddy.lua from overriding sequences
    ent.HasStopped = true
    
    ent:DrawShadow( false )
    
    if ent.StopMoving then ent:StopMoving() end
end

local function SetLockedIdleAnimation(ent)
    if not IsValid(ent) then return end
    local idleName = ent.IdleAnimation or "idle"
    local idleSeq = ent:LookupSequence(idleName)
    if not idleSeq or idleSeq == -1 then
        idleSeq = ent:LookupSequence("idle")
    end
    if idleSeq and idleSeq ~= -1 then
        ent:ResetSequence(idleSeq)
        ent:SetCycle(0)
        ent:SetPlaybackRate(ent.IdleAnimRate or 1)
    else
        ent:ResetSequenceInfo()
        ent:SetPlaybackRate(1)
    end
end

-- Helper: Force Sequence Playback (prevents DrGBase/default anim override)
local function ForceSequenceLocked(ent, sequenceName, fallbackDuration, playbackRate)
    if not IsValid(ent) then return 0 end

    local seq = ent:LookupSequence(sequenceName or "")
    if not seq or seq == -1 then
        return fallbackDuration or 0
    end

    local seqDuration = ent:SequenceDuration(seq)
    if not seqDuration or seqDuration <= 0 then
        seqDuration = fallbackDuration or 1
    end

    local playDuration = math.max(seqDuration, 0.05)
    local freezeHold = 0.15
    local totalLock = playDuration + freezeHold
    local now = CurTime()

    ent.JOC_ForcedAnimSeq = seq
    ent.JOC_ForcedAnimName = sequenceName
    ent.JOC_ForcedAnimRate = playbackRate or 1
    ent.JOC_ForcedAnimEndAt = now + playDuration
    ent.JOC_ForcedAnimFreezeUntil = now + totalLock
    ent.JOC_ForcedAnimFrozen = false
    ent.JOC_ForcedAnimUntil = ent.JOC_ForcedAnimFreezeUntil
    ent.JOC_AnimLockedUntil = ent.JOC_ForcedAnimFreezeUntil
    ent.AutomaticFrameAdvance = true
    ent.HasStopped = true

    if ent.JOC_ForceAnimHookID then
        hook.Remove("Think", ent.JOC_ForceAnimHookID)
    end

    ent:ResetSequence(seq)
    ent:SetCycle(0)
    ent:SetPlaybackRate(ent.JOC_ForcedAnimRate)

    local hookID = "JOC_ForceAnimOneShot_" .. ent:EntIndex()
    ent.JOC_ForceAnimHookID = hookID

    hook.Add("Think", hookID, function()
        if not IsValid(ent) then
            hook.Remove("Think", hookID)
            return
        end

        if not ent.JOC_ForcedAnimFreezeUntil then
            hook.Remove("Think", hookID)
            return
        end

        if (not ent.JOC_ForcedAnimFrozen) and ent.JOC_ForcedAnimEndAt and CurTime() >= ent.JOC_ForcedAnimEndAt then
            ent.JOC_ForcedAnimFrozen = true
            ent:SetCycle(1)
            ent:SetPlaybackRate(0)
        end

        if CurTime() >= ent.JOC_ForcedAnimFreezeUntil then
            ent:SetPlaybackRate(1)
            ent.JOC_ForcedAnimSeq = nil
            ent.JOC_ForcedAnimName = nil
            ent.JOC_ForcedAnimRate = nil
            ent.JOC_ForcedAnimEndAt = nil
            ent.JOC_ForcedAnimFreezeUntil = nil
            ent.JOC_ForcedAnimFrozen = nil
            ent.JOC_ForcedAnimUntil = nil
            ent.JOC_AnimLockedUntil = nil
            if ent.JOC_ForceAnimHookID == hookID then
                ent.JOC_ForceAnimHookID = nil
            end
            hook.Remove("Think", hookID)
        end
    end)

    return totalLock
end

-- Helper: Unlock AI (Restore for Chase Mode - Using DrGBase Official Method)
local function UnlockAI(ent)
    print("[JOC] Unlocking Freddy AI... (Waiting 1s)")
    
    -- Add 1s delay before allowing movement
    timer.Simple(1, function()
        if not IsValid(ent) then return end
        
        -- Restore DrGBase AI
        if ent.SetAIDisabled then ent:SetAIDisabled(false) end
        ent.DRG_NoAI = false
        
        -- Restore movement and collision to defaults from NPC script
        ent:SetModelScale(1.15) -- Default scale
        ent:SetMoveType(ent._JOC_OldMoveType or MOVETYPE_STEP)
        ent:SetNotSolid(false)
        ent:SetCollisionGroup(COLLISION_GROUP_NPC) -- Default collision group
        ent:SetCustomCollisionCheck(true) -- CRITICAL for ShouldCollide hook
        ent:DrawShadow(true)
        
        -- Cleanup animation hooks/locks from forced one-shot animation
        if ent.JOC_AnimHookID then
            hook.Remove("Think", ent.JOC_AnimHookID)
            ent.JOC_AnimHookID = nil
        end
        if ent.JOC_ForceAnimHookID then
            hook.Remove("Think", ent.JOC_ForceAnimHookID)
            ent.JOC_ForceAnimHookID = nil
        end

        ent.JOC_ForcedAnimSeq = nil
        ent.JOC_ForcedAnimName = nil
        ent.JOC_ForcedAnimRate = nil
        ent.JOC_ForcedAnimEndAt = nil
        ent.JOC_ForcedAnimFreezeUntil = nil
        ent.JOC_ForcedAnimFrozen = nil
        ent.JOC_ForcedAnimUntil = nil
        ent.JOC_AnimLockedUntil = nil
        ent.AutomaticFrameAdvance = true
        
        -- Locomotor Reset
        ent:SetVelocity(Vector(0, 0, 0))
        if ent.loco and ent.loco.ClearStuck then ent.loco:ClearStuck() end
        
        -- Nudge up slightly to prevent floor intersection
        ent:SetPos(ent:GetPos() + Vector(0, 0, 1))
        
        -- Animation Cleanup
        ent.HasStopped = false
        ent.JOC_IsChasing = true
        ent.JOC_JustUnlockedUntil = CurTime() + 1.0
        ent:SetPlaybackRate(1.0)
        ent:ResetSequenceInfo()

        -- Force immediate visible chase animation handoff
        local chaseSeq = ent:LookupSequence("run2")
        if not chaseSeq or chaseSeq == -1 then
            chaseSeq = ent:LookupSequence("walk")
        end
        if chaseSeq and chaseSeq ~= -1 then
            ent:ResetSequence(chaseSeq)
            ent:SetCycle(0)
            ent:SetPlaybackRate(ent.RunAnimRate or 1)
        end
        
        -- Restore Sounds (if silenced during music box)
        if ent._JOC_OldIdleSounds then
            ent.OnIdleSounds = ent._JOC_OldIdleSounds
            ent._JOC_OldIdleSounds = nil
        end
        if ent._JOC_OldStepSFX then
            ent.StepSFX = ent._JOC_OldStepSFX
            ent._JOC_OldStepSFX = nil
        end
        
        -- Target nearest player
        local plys = player.GetHumans()
        local nearest = nil
        local minDist = math.huge
        local pos = ent:GetPos()

        for _, ply in ipairs(plys) do
            if IsValid(ply) and ply:Alive() then
                local dist = pos:DistToSqr(ply:GetPos())
                if dist < minDist then
                    minDist = dist
                    nearest = ply
                end
            end
        end

        if IsValid(nearest) then
            ent:SetEnemy(nearest)
            print("[JOC] Freddy AI Unlocked and Targeted Nearest: " .. nearest:Nick())
        end
    end)
end

-- API: Despawn Freddy (Reset stages)
function JOC.AI.Freddy.Despawn()
    if IsValid(JOC.AI.Freddy.npcEnt) then
        print("[JOC] Despawning Freddy (Triggered by another chase)")
        JOC.AI.Freddy.npcEnt:Remove()
    end
    
    currentStage = 0
    JOC.AI.Freddy.CurrentStage = 0
    JOC.AI.Freddy.npcEnt = nil
    
    -- Stop move timer
    timer.Remove("JOC_Freddy_MoveTimer")
end



local function ChooseFreddyFallbackPath(nextStage)
    local all = {"Left", "Center", "Right"}
    local valid = {}

    for _, side in ipairs(all) do
        local sideClosed = JOC.Doors and JOC.Doors.IsDoorSideStrictlyClosed and JOC.Doors.IsDoorSideStrictlyClosed(side)
        if sideClosed then
            local stage3Allowed = true
            if nextStage >= 3 and JOC.AI and JOC.AI.CanFreddyAdvanceToStage3 then
                stage3Allowed = JOC.AI.CanFreddyAdvanceToStage3(side)
            end
            if stage3Allowed then
                table.insert(valid, side)
            end
        end
    end

    if #valid == 0 then return nil end
    return valid[math.random(1, #valid)]
end

-- Logic: Move to Next Stage
function JOC.AI.Freddy.Move()
    if not active or JOC.FailStateTriggered then return end
    
    -- Safety: If Freddy is already chasing (Unlocked), do NOT move him back to a stage
    if IsValid(JOC.AI.Freddy.npcEnt) and not JOC.AI.Freddy.npcEnt.DRG_NoAI then 
        print("[JOC] Freddy Move aborted: Already in Chase Mode")
        return 
    end
    
    local nextStage = currentStage + 1
    if nextStage > 3 then nextStage = 3 end

    local currentSideClosed = JOC.Doors and JOC.Doors.IsDoorSideStrictlyClosed and JOC.Doors.IsDoorSideStrictlyClosed(currentPathName)
    local stage3Blocked = (nextStage >= 3) and (JOC.AI and JOC.AI.CanFreddyAdvanceToStage3 and (not JOC.AI.CanFreddyAdvanceToStage3(currentPathName)))

    if (not currentSideClosed) or stage3Blocked then
        local fallback = ChooseFreddyFallbackPath(nextStage)
        if fallback then
            local oldPath = currentPathName
            if oldPath ~= fallback then
                if oldPath and JOC.AI.ReleaseRoom then JOC.AI.ReleaseRoom(oldPath) end
                currentPathName = fallback
                if JOC.AI.ClaimRoom then JOC.AI.ClaimRoom(currentPathName, "Freddy") end
                print("[JOC] Freddy retargeted from " .. tostring(oldPath) .. " to " .. tostring(currentPathName) .. " (nextStage " .. tostring(nextStage) .. ").")
            end
        else
            print("[JOC] Freddy blocked (door open or stage-3 occupied). Retrying move in 5s.")
            timer.Create("JOC_Freddy_MoveTimer", 5, 1, JOC.AI.Freddy.Move)
            return
        end
    end

    if nextStage >= 3 and JOC.AI and JOC.AI.CanFreddyAdvanceToStage3 and not JOC.AI.CanFreddyAdvanceToStage3(currentPathName) then
        print("[JOC] Freddy stage 3 blocked on " .. tostring(currentPathName) .. ". Retrying in 5s.")
        timer.Create("JOC_Freddy_MoveTimer", 5, 1, JOC.AI.Freddy.Move)
        return
    end

    local pathData = JOC.AI.Freddy.Paths[currentPathName]
    if not pathData then return end
    
    -- If reached the door (Stage 3), stay there!
    -- Logic removed: Random "give up" chance. Freddy now waits indefinitely.

    
    -- Stage progression
    currentStage = nextStage
    JOC.AI.Freddy.CurrentStage = currentStage
    
    local stageData = pathData[currentStage]
    if not stageData then return end
    
    print("[JOC] Freddy Moving to Stage " .. currentStage .. " (" .. currentPathName .. ")")
    
    -- Notify Clients of Camera Movement
    local camID = JOC.AI.Freddy.CameraMap[currentPathName]
    if camID then
        JOC.AI.Freddy.CurrentCameraID = camID
        
        -- Trigger Camera Static Effect on Move
        net.Start("JOC_Static_Effect")
        net.WriteInt(camID, 4)
        net.WriteFloat(1.5) -- Duration
        net.WriteString("Freddy")
        net.Broadcast()
        
        net.Start("JOC_AI_Movement")
        net.WriteInt(camID, 4)
        net.Broadcast()
    end
    
    -- If NPC doesn't exist, create it
    if not IsValid(JOC.AI.Freddy.npcEnt) then
        JOC.AI.Freddy.npcEnt = ents.Create(JOC.AI.Freddy.Class)
        if not IsValid(JOC.AI.Freddy.npcEnt) then
            print("[JOC] Failed to create Freddy NPC!")
            return
        end
        JOC.AI.Freddy.npcEnt:Spawn()
        JOC.AI.Freddy.npcEnt:Activate()
        LockdownAI(JOC.AI.Freddy.npcEnt)
    end
    
    -- Teleport to new position
    local finalPos = SnapToGround(JOC.AI.Freddy.npcEnt, stageData.pos)
    JOC.AI.Freddy.npcEnt:SetPos(finalPos)
    JOC.AI.Freddy.npcEnt:SetAngles(stageData.ang)
    SetLockedIdleAnimation(JOC.AI.Freddy.npcEnt)
    
    -- CRITICAL: Ensure AI remains locked during normal gameplay
    -- AI should only be unlocked during the final chase sequence
    LockdownAI(JOC.AI.Freddy.npcEnt)
    
    -- Move Laugh Snd (Except first spawn or after flash)
    if not JOC.AI.Freddy.npcEnt._JOC_FirstSpawn and not JOC.AI.Freddy._SuppressNextLaugh then
        local laughSnd = table.Random(JOC.AI.Freddy.LaughSounds)
        JOC.AI.Freddy.npcEnt:EmitSound(laughSnd, 75, 90, 0.85, CHAN_AUTO, 0, 31) 
    else
        JOC.AI.Freddy.npcEnt._JOC_FirstSpawn = nil
        JOC.AI.Freddy._SuppressNextLaugh = nil
    end
    
    -- Schedule next move (Move loop stops at Stage 3)
    if currentStage < 3 then
        local params = JOC.GetCurrentPhaseParams()
        local moveRange = params.FreddyMove or {15, 30}
        local nextMoveTime = math.random(moveRange[1], moveRange[2])
        
        timer.Create("JOC_Freddy_MoveTimer", nextMoveTime, 1, JOC.AI.Freddy.Move)
        print("[JOC] Freddy - Next move in " .. nextMoveTime .. "s")
    else
        print("[JOC] Freddy reached door. Movement loop stopped.")
    end
    
    -- CRITICAL: Fail Timer Logic (Door Presence)
    -- If Stage 3 (Door) is reached, start the "Lights Out" timer.
    -- We ONLY start it once to prevent resets from redundant calls.
    if currentStage == 3 then
        if not timer.Exists("JOC_Freddy_DoorTimer") then
            local params = JOC.GetCurrentPhaseParams()
            local failDuration = params.FailTimer or 30
            print("[JOC] Freddy at Door (" .. currentPathName .. ")! Fail timer started: " .. failDuration .. "s")
            
            timer.Create("JOC_Freddy_DoorTimer", failDuration, 1, function()
                if active and currentStage == 3 and not JOC.FailStateTriggered then
                    print("[JOC] Freddy sat at door too long! Triggering Fail State.")
                    if JOC.TriggerFailState then JOC.TriggerFailState() end
                end
            end)
        end
    else
        if timer.Exists("JOC_Freddy_DoorTimer") then timer.Remove("JOC_Freddy_DoorTimer") end
    end
end

-- Logic: Start AI
function JOC.AI.Freddy.Start(suppressInitialLaugh, initialDelay)
    active = true
    currentStage = 0
    JOC.AI.Freddy.CurrentStage = 0
    
    -- Freddy only comes from center doors.
    local paths = {"Center"}
    
    local foundPath = nil
    for _, p in ipairs(paths) do
        if not JOC.AI.GetRoomOccupant or not JOC.AI.GetRoomOccupant(p) then
            foundPath = p
            break
        end
    end
    
    if not foundPath then 
        foundPath = paths[1] -- Fallback
    end
    
    currentPathName = foundPath
    if JOC.AI.ClaimRoom then JOC.AI.ClaimRoom(foundPath, "Freddy") end
    
    local params = JOC.GetCurrentPhaseParams()
    local delay = initialDelay or math.random(params.FreddyMove[1], params.FreddyMove[2])
    
    print("[JOC] Freddy Start() called. Cooldown: " .. delay .. "s (Phase range: " .. params.FreddyMove[1] .. "-" .. params.FreddyMove[2] .. "s)")
    
    -- Safety: Remove any existing move timer to prevent overlap
    if timer.Exists("JOC_Freddy_MoveTimer") then timer.Remove("JOC_Freddy_MoveTimer") end
    -- Safety: Remove door timer if it exists (cooldown means he left the door)
    if timer.Exists("JOC_Freddy_DoorTimer") then timer.Remove("JOC_Freddy_DoorTimer") end

    timer.Create("JOC_Freddy_StartTimer", delay, 1, function()
        if active then 
            print("[JOC] Freddy spawning now after " .. delay .. "s cooldown")
            -- Set flag BEFORE calling Move() so it's ready when the NPC spawns
            if suppressInitialLaugh then
                JOC.AI.Freddy._SuppressNextLaugh = true
            end
            JOC.AI.Freddy.Move() 
        end
    end)
end

-- Logic: Clear and Force Spawn (Fail State)
function JOC.AI.Freddy.TriggerFailStateAppearance()
    active = true -- Force active status for rendering
    
    -- Pick Center Path
    currentPathName = "Center"
    currentStage = 3
    JOC.AI.Freddy.CurrentStage = 3
    
    -- Remove any timers
    if timer.Exists("JOC_Freddy_MoveTimer") then timer.Remove("JOC_Freddy_MoveTimer") end
    if timer.Exists("JOC_Freddy_StartTimer") then timer.Remove("JOC_Freddy_StartTimer") end
    if timer.Exists("JOC_Freddy_DoorTimer") then timer.Remove("JOC_Freddy_DoorTimer") end

    -- CRITICAL: Remove existing Freddy if he exists (from normal gameplay)
    if IsValid(JOC.AI.Freddy.npcEnt) then
        print("[JOC] Removing existing Freddy before fail state appearance")
        JOC.AI.Freddy.npcEnt:Remove()
        JOC.AI.Freddy.npcEnt = nil
    end

    -- Move Existing or Create New
    local stageData = JOC.AI.Freddy.Paths["Center"][3]
    if not IsValid(JOC.AI.Freddy.npcEnt) then
        JOC.AI.Freddy.npcEnt = ents.Create(JOC.AI.Freddy.Class)
        if IsValid(JOC.AI.Freddy.npcEnt) then
            JOC.AI.Freddy.npcEnt:Spawn()
            JOC.AI.Freddy.npcEnt:Activate()
            LockdownAI(JOC.AI.Freddy.npcEnt)
        end
    end
    
    if IsValid(JOC.AI.Freddy.npcEnt) then
        local finalPos = SnapToGround(JOC.AI.Freddy.npcEnt, stageData.pos)
        JOC.AI.Freddy.npcEnt:SetPos(finalPos)
        JOC.AI.Freddy.npcEnt:SetAngles(stageData.ang)
        
        -- Permanent creepy idle
        JOC.AI.Freddy.npcEnt:ResetSequence(JOC.AI.Freddy.npcEnt:LookupSequence("idle3"))
        JOC.AI.Freddy.npcEnt:SetCycle(0)
        
        -- EXPLICIT: Enable lights for the fail state appearance
        if IsValid(JOC.AI.Freddy.npcEnt.FL_ENT) then 
            JOC.AI.Freddy.npcEnt.FL_ENT:Input("TurnOn") 
        end
        if IsValid(JOC.AI.Freddy.npcEnt.DL_ENT) then 
            JOC.AI.Freddy.npcEnt.DL_ENT:Input("TurnOff") 
        end

        if IsValid(JOC.AI.Freddy.npcEnt.DL_ENT) then 
            JOC.AI.Freddy.npcEnt.DL_ENT:Input("TurnOff") 
        end

        -- SILENCE FREDDY IMMEDIATELY (Bug: Noises during fail state appearance)
        if not JOC.AI.Freddy.npcEnt._JOC_OldIdleSounds then
            JOC.AI.Freddy.npcEnt._JOC_OldIdleSounds = JOC.AI.Freddy.npcEnt.OnIdleSounds
            JOC.AI.Freddy.npcEnt.OnIdleSounds = {} -- Clear idle laughs
        end
        if not JOC.AI.Freddy.npcEnt._JOC_OldStepSFX then
            JOC.AI.Freddy.npcEnt._JOC_OldStepSFX = JOC.AI.Freddy.npcEnt.StepSFX
            JOC.AI.Freddy.npcEnt.StepSFX = function() end -- Override footstep function to be silent
        end
    end
    
    -- Broadcast static for center cam
    local camID = JOC.AI.Freddy.CameraMap["Center"]
    if camID then
        JOC.AI.Freddy.CurrentCameraID = camID
        net.Start("JOC_AI_Movement")
        net.WriteInt(camID, 4)
        net.Broadcast()
    end
end

function JOC.AI.Freddy.GetCurrentRoomAndStage()
    return currentPathName, currentStage
end

-- Logic: Stop AI (Despawn)
function JOC.AI.Freddy.Stop()
    active = false
    if timer.Exists("JOC_Freddy_MoveTimer") then timer.Remove("JOC_Freddy_MoveTimer") end
    if timer.Exists("JOC_Freddy_StartTimer") then timer.Remove("JOC_Freddy_StartTimer") end
    if timer.Exists("JOC_Freddy_FailFlicker") then timer.Remove("JOC_Freddy_FailFlicker") end
    if timer.Exists("JOC_Freddy_FailApproachSteps") then timer.Remove("JOC_Freddy_FailApproachSteps") end
    JOC.Freddy_ChaseStarted = false
    JOC.Freddy_MusicBoxFinished = false
    
    if IsValid(JOC.AI.Freddy.npcEnt) then
        -- Only remove if it's NOT a menu NPC (Just in case)
        if not JOC.AI.Freddy.npcEnt.JOC_IsMenuNPC then
            JOC.AI.Freddy.npcEnt:Remove()
        end
    end

    -- Release Room
    if currentPathName then
        if JOC.AI.ReleaseRoom then JOC.AI.ReleaseRoom(currentPathName) end
    end

    JOC.AI.Freddy.npcEnt = nil
    currentPathName = nil
    currentStage = 0
    JOC.AI.Freddy.CurrentCameraID = -1
    JOC.AI.Freddy.CurrentStage = 0
end

hook.Add("JOC_GameStart", "JOC_AI_Freddy_Start", function()
    JOC.AI.Freddy.Start(false, 30) -- 30 second initial delay before first spawn
end)

hook.Add("JOC_GameStop", "JOC_AI_Freddy_Stop", function()
    JOC.AI.Freddy.Stop()
end)

-- Flash Interaction Logic
hook.Add("JOC_Animatronic_Flashed", "JOC_AI_Freddy_Flash", function(ent)
    if not active or not IsValid(JOC.AI.Freddy.npcEnt) or JOC.FailStateTriggered then return end
    
    if currentStage < 3 then return end
    if JOC.AI.Freddy._FlashRetreatActive then return end
    if (JOC.AI.Freddy.npcEnt.JOC_ActionLockUntil or 0) > CurTime() then return end
    
    local doorName = ent:GetName() or "unknown"
    local expectedPath = nil
    if doorName == "lr_doorleft" then expectedPath = "Left"
    elseif doorName == "lr_doorright" then expectedPath = "Right"
    elseif doorName:find("doubledoor") then expectedPath = "Center" end

    if expectedPath ~= currentPathName then return end
    
    print("[JOC] Freddy Flashed! Retreating...")
    JOC.AI.Freddy._FlashRetreatActive = true
    
    -- CRITICAL: Cancel the default auto-close timer so the door stays open until the slam
    if JOC.Doors and JOC.Doors.CancelAutoClose then
        JOC.Doors.CancelAutoClose(ent)
    end
    
    -- CRITICAL: Reset fail timer and increment flash count
    if JOC.AddFlash then 
        JOC.AddFlash(ent)
    end
    
    -- CRITICAL: Stop Door Timer (Player survived!)
    if timer.Exists("JOC_Freddy_DoorTimer") then timer.Remove("JOC_Freddy_DoorTimer") end
    
    -- 1. Play scream sound
    JOC.AI.Freddy.npcEnt:EmitSound("tjoc/animatronics/freddy/SFX_Office_FreddyFlash.ogg", 120, 100, 1, CHAN_AUTO, 0)
    
    -- 2. Play Jumpscare Animation (Single-shot only)
    -- Enforce jumpscare animation ownership to prevent NPC default animation override
    local animDelay = ForceSequenceLocked(JOC.AI.Freddy.npcEnt, "jumpscare", 1.9, 1.0)
    JOC.AI.Freddy.npcEnt.JOC_ActionLockUntil = CurTime() + animDelay

    -- Keep Freddy frozen on the final frame until despawn so the flash animation cannot loop/repeat.
    local flashFreezeUntil = CurTime() + 6.0
    JOC.AI.Freddy.npcEnt.JOC_AutoLoopSequence = false
    JOC.AI.Freddy.npcEnt.JOC_ForcedAnimFreezeUntil = flashFreezeUntil
    JOC.AI.Freddy.npcEnt.JOC_ForcedAnimUntil = flashFreezeUntil
    JOC.AI.Freddy.npcEnt.JOC_AnimLockedUntil = flashFreezeUntil

    -- Lock out Freddy's camera for the full flash/retreat window
    local camID = JOC.AI.Freddy.CameraMap[currentPathName]
    if camID then
        local lockDuration = animDelay + 0.5
        net.Start("JOC_Static_Effect")
        net.WriteInt(camID, 4)
        net.WriteFloat(lockDuration)
        net.WriteString("Freddy")
        net.Broadcast()
    end

    -- Close the flashed door exactly 1 second after the flash trigger.
    timer.Simple(1.0, function()
        if not active or not IsValid(JOC.AI.Freddy.npcEnt) then return end
        if JOC.Doors and JOC.Doors.ForceClose then JOC.Doors.ForceClose(ent) end
    end)

    -- Retreat after flash (synced to forced animation duration)
    timer.Simple(animDelay, function()
        if not active or not IsValid(JOC.AI.Freddy.npcEnt) then return end
        
        -- Trigger camera static pulse on the camera where Freddy was
        local camID = JOC.AI.Freddy.CameraMap[currentPathName]
        if camID then
            net.Start("JOC_AI_Movement")
            net.WriteInt(camID, 4)
            net.Broadcast()
        end
        
        -- Delay actual despawn by 0.5 seconds (Door closes -> Wait -> Despawn)
        timer.Simple(0.5, function()
            local finalizeID = "JOC_Freddy_FlashFinalize"

            timer.Create(finalizeID, 0.15, 0, function()
                if not active then
                    timer.Remove(finalizeID)
                    JOC.AI.Freddy._FlashRetreatActive = nil
                    return
                end

                if currentPathName and JOC.Doors and JOC.Doors.IsDoorSideStrictlyClosed and not JOC.Doors.IsDoorSideStrictlyClosed(currentPathName) then
                    return
                end

                timer.Remove(finalizeID)

                -- Cleanup visual/animation state before despawn
                if IsValid(JOC.AI.Freddy.npcEnt) then
                    local fEnt = JOC.AI.Freddy.npcEnt
                    fEnt:SetPlaybackRate(1)
                    fEnt.JOC_ForcedAnimSeq = nil
                    fEnt.JOC_ForcedAnimName = nil
                    fEnt.JOC_ForcedAnimRate = nil
                    fEnt.JOC_ForcedAnimEndAt = nil
                    fEnt.JOC_ForcedAnimFreezeUntil = nil
                    fEnt.JOC_ForcedAnimFrozen = nil
                    fEnt.JOC_ForcedAnimUntil = nil
                    fEnt.JOC_AnimLockedUntil = nil
                    if IsValid(fEnt.FL_ENT) then
                        fEnt.FL_ENT:SetKeyValue("lightcolor", "255 255 255 255")
                        fEnt.FL_ENT:Input("TurnOn")
                    end
                    if IsValid(fEnt.DL_ENT) then
                        fEnt.DL_ENT:SetKeyValue("_light", "255 255 255 255")
                        fEnt.DL_ENT:Input("TurnOn")
                    end
                end

                -- Despawn Freddy immediately
                if IsValid(JOC.AI.Freddy.npcEnt) then
                    JOC.AI.Freddy.npcEnt:Remove()
                    JOC.AI.Freddy.npcEnt = nil
                end
                
                -- Release room and restart after brief delay
                timer.Simple(0.3, function()
                    if active then
                        if JOC.AI.ReleaseRoom then JOC.AI.ReleaseRoom(currentPathName) end
                        print("[JOC] Freddy flashed! Calling Start() to begin cooldown...")
                        JOC.AI.Freddy._FlashRetreatActive = nil
                        JOC.AI.Freddy.Start(true) -- Suppress laugh after flash retreat
                    end
                end)
            end)
        end)
    end) -- Closing parentheses for the 2.4s timer were missing/misaligned in my thoughtful reconstruction, need to ensure I match the file structure.
end)



-- Final Fail State Phase
function JOC.AI.Freddy.StartGenericFailState()
    if not JOC.FailStateTriggered then return end
    
    print("[JOC] Freddy Music Box Started")
    local ent = JOC.AI.Freddy.npcEnt
    if not IsValid(ent) then return end
    
    -- Sound suppression already handled in TriggerFailStateAppearance
    
    ent:EmitSound("tjoc/animatronics/freddy/freddy_musicbox.ogg", 85, 100, 1, CHAN_AUTO) 
    
    local flickerTimerID = "JOC_Freddy_FailFlicker"
    local function DoRandomFlicker()
        if not IsValid(ent) or not JOC.FailStateTriggered or JOC.Freddy_MusicBoxFinished then 
            return 
        end
        
        local flickerOn = math.random() > 0.5
        
        if IsValid(ent.FL_ENT) then
            if flickerOn then
                ent.FL_ENT:Input("TurnOn")
                ent.FL_ENT:SetKeyValue("brightness", "1.2")
            else
                ent.FL_ENT:Input("TurnOff")
            end
        end
        
        if IsValid(ent.DL_ENT) then
            if flickerOn then
                ent.DL_ENT:Input("TurnOn")
                ent.DL_ENT:SetKeyValue("brightness", "0.5")
            else
                ent.DL_ENT:Input("TurnOff")
            end
        end
        
        timer.Simple(math.Rand(0.01, 0.2), DoRandomFlicker)
    end
    DoRandomFlicker()
    
    local raidDuration = math.random(5, 55)
    JOC.Freddy_ChaseStarted = false
    JOC.Freddy_MusicBoxFinished = false
    
    timer.Simple(raidDuration, function()
        if IsValid(ent) and JOC.FailStateTriggered then
            ent:StopSound("tjoc/animatronics/freddy/freddy_musicbox.ogg")
            JOC.Freddy_MusicBoxFinished = true -- This stops the flicker timer
            
            -- Turn lights OFF strictly
            if IsValid(ent.FL_ENT) then ent.FL_ENT:Input("TurnOff") end
            if IsValid(ent.DL_ENT) then 
                ent.DL_ENT:Input("TurnOff") 
            end
            
            timer.Simple(10, function()
                if IsValid(ent) and JOC.FailStateTriggered then
                    JOC.Freddy_ChaseStarted = false
                    
                    if IsValid(ent.FL_ENT) then
                        ent.FL_ENT:SetKeyValue("brightness", "1")
                        ent.FL_ENT:Input("TurnOn")
                    end
                    if IsValid(ent.DL_ENT) then
                        ent.DL_ENT:SetKeyValue("brightness", "0.5")
                        ent.DL_ENT:Input("TurnOn") -- Steady light after music box
                    end
                    
                    local threshold = JOC.AI.Freddy.JumpscareThreshold
                    local targetPos = threshold and threshold.pos or ent:GetPos()
                    local targetAng = threshold and threshold.ang or ent:GetAngles()

                    print("[JOC] !!! BLACKOUT ENDED: FREDDY CENTER-DOOR JUMPSCARE APPROACH !!!")

                    local glideDuration = 0.7
                    local moveSeq = ent:LookupSequence("run2")
                    if not moveSeq or moveSeq == -1 then
                        moveSeq = ent:LookupSequence("walk")
                    end
                    if moveSeq and moveSeq ~= -1 then
                        ent:ResetSequence(moveSeq)
                        ent:SetCycle(0)
                        ent:SetPlaybackRate(1.15)
                    end

                    timer.Remove("JOC_Freddy_FailApproachSteps")
                    timer.Create("JOC_Freddy_FailApproachSteps", 0.32, 0, function()
                        if not IsValid(ent) or not JOC.FailStateTriggered then
                            timer.Remove("JOC_Freddy_FailApproachSteps")
                            return
                        end
                        ent:EmitSound("tjoc/SFX_RoboStep" .. math.random(1, 3) .. ".ogg", 75, 100, 1, CHAN_AUTO, 0, 31)
                    end)

                    GlideTo(ent, targetPos, targetAng, glideDuration, function()
                        timer.Remove("JOC_Freddy_FailApproachSteps")
                        if not IsValid(ent) then return end

                        local victim = nil
                        for _, ply in ipairs(player.GetHumans()) do
                            if IsValid(ply) and ply:Alive() then
                                victim = ply
                                break
                            end
                        end

                        if IsValid(victim) and ent.JumpscareEntity and ent.CallInCoroutine then
                            ent:CallInCoroutine(function(self, target)
                                if IsValid(self) and IsValid(target) then
                                    self:JumpscareEntity(target)
                                end
                            end, victim)
                        elseif JOC.TriggerGlobalJumpscare then
                            JOC.TriggerGlobalJumpscare("FreddyFailState", ent, nil, 0)
                        end
                    end)
                end
            end)
        end
    end)
end

-- Logic consolidated into sh_doors.lua
