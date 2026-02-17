-- Bonnie Analysis & Logic
JOC = JOC or {}
JOC.AI = JOC.AI or {}
JOC.AI.Bonnie = {}

JOC.AI.Bonnie.Class = "npc_drg_ignited_bonnie"

-- Positions (Single position per camera)
JOC.AI.Bonnie.Positions = {
    ["Right"] = { pos = Vector(-151.905533, -292.697479, 65.031250), ang = Angle(0, 50, 0) },
    ["Center"] = { pos = Vector(117.810463, -399.656158, 64.031250), ang = Angle(0, 130, 0) },
    ["Left"] = { pos = Vector(-247.958664, -271.772583, 65.031250), ang = Angle(0, 150, 0) }
}

-- Camera Mapping (Name -> ID)
JOC.AI.Bonnie.CameraMap = {
    ["Center"] = 0,
    ["Left"] = 1,
    ["Right"] = 2
}

-- Look Mapping (ID -> Name)
JOC.AI.Bonnie.CameraMapReverse = {
    [0] = "Center",
    [1] = "Left",
    [2] = "Right"
}

-- State
local currentPathName = nil -- "Right", "Center", "Left" or nil
local npcEnt = nil
local active = false
local isAttacking = false 

-- Networking
if SERVER then
    util.AddNetworkString("JOC_Bonnie_LookedAt")
    util.AddNetworkString("JOC_Bonnie_AttackStart") -- Jumpscare sound trigger
    util.AddNetworkString("JOC_Bonnie_State") -- Inform client where Bonnie is for detection
end

-- Helper: Snap to Ground
local function SnapToGround(ent, pos)
    local tr = util.TraceLine({
        start = pos + Vector(0, 0, 50),
        endpos = pos - Vector(0, 0, 200),
        filter = ent,
        mask = MASK_SOLID
    })
    return tr.Hit and (tr.HitPos + Vector(0, 0, 1)) or pos
end

-- Helper: Get Head Position
function JOC.AI.Bonnie.GetHeadPos()
    if not IsValid(npcEnt) then return nil end
    
    -- Try common bone names
    local boneNames = {"bonnie head", "ValveBiped.Bip01_Head1", "Head", "Bip01_Head1", "joint_head"}
    for _, name in ipairs(boneNames) do
        local boneID = npcEnt:LookupBone(name)
        if boneID then
            local pos, _ = npcEnt:GetBonePosition(boneID)
            if pos then return pos end
        end
    end
    
    -- Fallback: Top of hull + logic check
    return npcEnt:GetPos() + Vector(0, 0, 65) 
end

-- Helper: Smooth Glide
local function GlideTo(ent, targetPos, targetAng, duration, callback)
    if not IsValid(ent) then return end
    local startPos = ent:GetPos()
    local startAng = ent:GetAngles()
    local startTime = CurTime()
    
    local hookID = "JOC_Glide_" .. ent:EntIndex()
    hook.Add("Think", hookID, function()
        if not IsValid(ent) then
            hook.Remove("Think", hookID)
            return
        end
        
        local fraction = math.Clamp((CurTime() - startTime) / duration, 0, 1)
        
        -- Interpolate
        local currentPos = LerpVector(fraction, startPos, targetPos)
        local currentAng = LerpAngle(fraction, startAng, targetAng)
        
        -- Apply (with ground snapping for each step)
        ent:SetPos(SnapToGround(ent, currentPos))
        ent:SetAngles(currentAng)
        
        if fraction >= 1 then
            hook.Remove("Think", hookID)
            if callback then callback() end
        end
    end)
end

-- Helper: Lockdown AI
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
    
    
    -- Prevent npc script from overriding sequences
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

-- Helper: Unlock AI
local function UnlockAI(ent)
    local function RestoreLogic()
        if not IsValid(ent) then return end
        print("[JOC] Bonnie AI Restoration Complete.")
        
        -- Restore DrGBase AI
        if ent.SetAIDisabled then ent:SetAIDisabled(false) end
        ent.DRG_NoAI = false
        
        -- Restore movement and collision
        ent:SetModelScale(1.15)
        ent:SetMoveType(ent._JOC_OldMoveType or MOVETYPE_STEP)
        ent:SetNotSolid(false)
        ent:SetCollisionGroup(COLLISION_GROUP_NPC)
        ent:SetCustomCollisionCheck(true)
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

        -- Locomotor Reset and anti-stuck handoff
        ent:SetVelocity(Vector(0, 0, 0))
        if ent.loco and ent.loco.ClearStuck then ent.loco:ClearStuck() end
        ent:SetPos(SnapToGround(ent, ent:GetPos() + ent:GetForward() * 12))

        ent.JOC_IsChasing = true
        ent.JOC_JustUnlockedUntil = CurTime() + 0.6
        isAttacking = false 
        ent.HasStopped = false
        ent:SetPlaybackRate(1.0)
        ent:ResetSequenceInfo()

        -- Force immediate visible chase animation handoff
        local chaseSeq = ent:LookupSequence("walk2")
        if not chaseSeq or chaseSeq == -1 then
            chaseSeq = ent:LookupSequence("walk")
        end
        if chaseSeq and chaseSeq ~= -1 then
            ent:ResetSequence(chaseSeq)
            ent:SetCycle(0)
            ent:SetPlaybackRate(ent.RunAnimRate or 1)
        end
        
        -- Target nearest player (small delay for stable nav handoff)
        timer.Simple(0.08, function()
            if not IsValid(ent) then return end
            ent:SetVelocity(Vector(0, 0, 0))
            if ent.loco and ent.loco.ClearStuck then ent.loco:ClearStuck() end

            local plys = player.GetHumans()
            local nearest = nil
            local minDist = math.huge
            local currentPos = ent:GetPos()

            for _, p in ipairs(plys) do
                if IsValid(p) and p:Alive() then
                    local dist = currentPos:DistToSqr(p:GetPos())
                    if dist < minDist then
                        minDist = dist
                        nearest = p
                    end
                end
            end

            if IsValid(nearest) then
                ent:SetEnemy(nearest)
                print("[JOC] Bonnie AI Unlocked and Targeting: " .. nearest:Nick())
            end
        end)
    end

    -- CENTER DOOR EXCEPTION: Instant Unlock
    if currentPathName == "Center" then
        print("[JOC] Bonnie at Center: Instant Unlock.")
        RestoreLogic()
        return
    end

    -- SIDE DOORS: side-correct glide thresholds
    print("[JOC] Bonnie at " .. (currentPathName or "Side") .. ": Gliding to threshold.")
    local targetPos, targetAng
    if currentPathName == "Left" then
        targetPos = Vector(248.907959, -247.958664, 65.031250)
        targetAng = Angle(0, -180, 0)
    else -- Right
        targetPos = Vector(-44.523098, -279.406189, 65.031250)
        targetAng = Angle(0, 0, 0)
    end

    -- Set Walk Animation for the glide
    local walkSeq = ent:LookupSequence("walk")
    if walkSeq and walkSeq ~= -1 then
        ent:ResetSequence(walkSeq)
        ent:SetCycle(0)
        ent:SetPlaybackRate(1.2)
    end
    
    GlideTo(ent, targetPos, targetAng, 0.8, RestoreLogic)
end


-- Logic: Spawn Bonnie (Activate)
function JOC.AI.Bonnie.Spawn()
    if not active or JOC.FailStateTriggered then return end -- Should only spawn if game is active
    
    -- Pick Random Spot (Filter out Freddy's Current Stage 3 Location)
    local allSpots = {"Right", "Center", "Left"}
    local validSpots = {}
    
    for _, s in ipairs(allSpots) do
        local camID = JOC.AI.Bonnie.CameraMap[s]
        
        -- Occupancy policy:
        -- - Bonnie/Foxy cannot stack on each other
        -- - Bonnie may share Freddy's camera unless Freddy is already at stage 3 on that side
        local occupant = JOC.AI.GetRoomOccupant and JOC.AI.GetRoomOccupant(s)
        local doorBusy = (JOC.Doors and JOC.Doors.IsDoorBusy and JOC.Doors.IsDoorBusy(s))
        local canUseRoom = (JOC.AI and JOC.AI.CanBonnieOrFoxyUseRoom and JOC.AI.CanBonnieOrFoxyUseRoom(s)) or true
        
        local freddyRoom, freddyStage = nil, 0
        if JOC.AI and JOC.AI.GetFreddyRoomStage then
            freddyRoom, freddyStage = JOC.AI.GetFreddyRoomStage()
        end
        
        local blockedByOccupant = occupant and occupant ~= "Freddy"
        local blockedByFreddyStage3 = (freddyRoom == s and (freddyStage or 0) >= 3)

        local sideClosed = JOC.Doors and JOC.Doors.IsDoorSideStrictlyClosed and JOC.Doors.IsDoorSideStrictlyClosed(s)

        if blockedByOccupant then
            print("[JOC] Skipping Bonnie spawn at " .. s .. " because " .. occupant .. " is there.")
        elseif blockedByFreddyStage3 or not canUseRoom then
            print("[JOC] Skipping Bonnie spawn at " .. s .. " because Freddy is already stage 3 there.")
        elseif doorBusy then
            print("[JOC] Skipping Bonnie spawn at " .. s .. " because door is BUSY.")
        elseif not sideClosed then
            print("[JOC] Skipping Bonnie spawn at " .. s .. " because door is NOT fully closed.")
        else
            table.insert(validSpots, s)
        end
    end
    
    local chosen = validSpots[math.random(1, #validSpots)]
    
    -- If no valid spots (all open), retry in 5s
    if #validSpots == 0 then
        print("[JOC] Bonnie Spawn Deferred: All doors are OPEN. Retrying in 5s.")
        timer.Create("JOC_Bonnie_Spawn", 5, 1, JOC.AI.Bonnie.Spawn)
        return
    end
    
    -- Claim Room IMMEDIATELY to prevent overlaps
    if JOC.AI.ClaimRoom then JOC.AI.ClaimRoom(chosen, "Bonnie") end
    
    -- Despawn if exists
    if IsValid(npcEnt) then 
        npcEnt:Remove() 
    end
    
    currentPathName = chosen
    local data = JOC.AI.Bonnie.Positions[chosen]
    
    print("[JOC] Bonnie Spawning at " .. chosen .. " (Pos: " .. tostring(data.pos) .. ")")
    
    npcEnt = ents.Create(JOC.AI.Bonnie.Class)
    if IsValid(npcEnt) then
        npcEnt:Spawn()
        npcEnt:Activate()
        LockdownAI(npcEnt)
        
        local finalPos = SnapToGround(npcEnt, data.pos)
        npcEnt:SetPos(finalPos)
        npcEnt:SetAngles(data.ang)
        SetLockedIdleAnimation(npcEnt)
        
        -- Play Arrival Sounds
        JOC.AI.Bonnie.PlaySound(finalPos)
        
        -- Tell Client
        net.Start("JOC_Bonnie_State")
        net.WriteInt(JOC.AI.Bonnie.CameraMap[chosen] or 0, 4)
        net.WriteEntity(npcEnt)
        net.Broadcast()
        
        -- Trigger Monitor Crackle
        net.Start("JOC_AI_Movement")
        net.WriteInt(JOC.AI.Bonnie.CameraMap[chosen] or 0, 4)
        net.Broadcast()
        
        -- Despawn Timer (10-30s if not looked at)
        local despawnTime = math.random(10, 30)
        timer.Create("JOC_Bonnie_Despawn", despawnTime, 1, JOC.AI.Bonnie.DespawnTimerExpired)
    end
end

function JOC.AI.Bonnie.DespawnTimerExpired()
    if IsValid(npcEnt) then
        print("[JOC] Bonnie Despawn Timer Expired")
        JOC.AI.Bonnie.Despawn(true)
    end
end

-- Sounds
JOC.AI.Bonnie.MoanSounds = {
    "tjoc/animatronics/bonnie/Animatronic_Moan_2.ogg",
    "tjoc/animatronics/bonnie/Animatronic_Moan_3.ogg",
    "tjoc/animatronics/bonnie/Animatronic_Moan_4.ogg"
}

JOC.AI.Bonnie.MoveSounds = {
    "tjoc/animatronics/bonnie/SFX_Office_BonnieMove_1.ogg",
    "tjoc/animatronics/bonnie/SFX_Office_BonnieMove_2.ogg",
    "tjoc/animatronics/bonnie/SFX_Office_BonnieMove_3.ogg",
    "tjoc/animatronics/bonnie/SFX_Office_BonnieMove_4.ogg"
}

function JOC.AI.Bonnie.PlaySound(pos)
    -- 1. Moan (Unmuffled, Radius 75)
    local moan = table.Random(JOC.AI.Bonnie.MoanSounds)
    sound.Play(moan, pos, 75, 100, 1)
    
    -- 2. Move Sound (Intermediate Muffle DSP 31)
    local move = table.Random(JOC.AI.Bonnie.MoveSounds)
    sound.Play(move, pos, 75, 90, 0.75, 31)
end

-- Logic: Despawn Bonnie
function JOC.AI.Bonnie.Despawn(scheduleNext)
    local path = currentPathName or "None"

    -- Enforce strict closed-door visibility rule for disappear transitions
    if currentPathName and JOC.Doors and JOC.Doors.IsDoorSideStrictlyClosed and not JOC.Doors.IsDoorSideStrictlyClosed(currentPathName) then
        timer.Create("JOC_Bonnie_DespawnRetry", 0.15, 1, function()
            JOC.AI.Bonnie.Despawn(scheduleNext)
        end)
        return
    end

    print("[JOC] Bonnie Despawning from " .. path .. " (ScheduleNext: " .. tostring(scheduleNext) .. ")")
    
    if IsValid(npcEnt) then
        timer.Remove("JOC_Glitch_" .. npcEnt:EntIndex())
        -- Play departure sound at his last position
        JOC.AI.Bonnie.PlaySound(npcEnt:GetPos())
        npcEnt:Remove()

        -- Trigger Phone Logic (First Despawn) - Only if he actually existed!
        if JOC.Phone and JOC.Phone.TriggerBonnieCall then
            JOC.Phone.TriggerBonnieCall()
        end
    end
    
    -- Release Room
    if currentPathName and JOC.AI.ReleaseRoom then
        JOC.AI.ReleaseRoom(currentPathName)
    end
    
    npcEnt = nil
    currentPathName = nil
    
    -- Tell Client (ID -1 = None)
    net.Start("JOC_Bonnie_State")
    net.WriteInt(-1, 4)
    net.WriteEntity(NULL)
    net.Broadcast()
    
    if scheduleNext and active and not JOC.FailStateTriggered then
        local params = JOC.GetCurrentPhaseParams()
        local spawnRange = params.BonnieSpawn or {45, 90}
        local nextSpawn = math.random(spawnRange[1], spawnRange[2])
        
        print("[JOC] Scheduling next Bonnie spawn in " .. nextSpawn .. "s (Phase-scaled)")
        timer.Create("JOC_Bonnie_Spawn", nextSpawn, 1, JOC.AI.Bonnie.Spawn)
    end


end

-- API: Is Bonnie Active at a specific door? (For Death Logic)
function JOC.AI.Bonnie.IsAtDoor(doorEnt)
    if not IsValid(npcEnt) or not currentPathName then return false end
    
    -- Strict check: Is this door on our assigned side?
    local doorSide = JOC.Doors.GetDoorSide(doorEnt)
    if doorSide and doorSide == currentPathName then
        return true
    end
    
    -- Fallback distance check (Safety)
    if doorEnt:GetPos():DistToSqr(npcEnt:GetPos()) < 200 * 200 then
        return true
    end
    return false
end

-- API: Block door interaction while Bonnie is in break/retreat/chase animation windows at this door
function JOC.AI.Bonnie.IsBusyAtDoor(doorEnt)
    if not IsValid(npcEnt) or not currentPathName then return false end

    local doorSide = JOC.Doors.GetDoorSide(doorEnt)
    if not doorSide or doorSide ~= currentPathName then return false end

    if isAttacking then return true end
    if npcEnt.JOC_IsChasing then return true end
    if (npcEnt.JOC_ActionLockUntil or 0) > CurTime() then return true end

    return false
end

-- API: Get Current Room (For Freddy Collision)
function JOC.AI.Bonnie.GetCurrentRoom()
    return currentPathName
end

function JOC.AI.Bonnie.Start()
    if JOC.FailStateTriggered then return end
    -- Bonnie now starts immediately for testing
    active = true
    JOC.AI.Bonnie.Despawn(false) -- Reset
    
    -- Initial Spawn Timer based on difficulty
    local params = JOC.GetCurrentPhaseParams()
    local spawnRange = params.BonnieSpawn or {45, 90}
    local nextSpawn = math.random(spawnRange[1], spawnRange[2])
    
    print("[JOC] Bonnie AI Started. First spawn in " .. nextSpawn .. "s")
    timer.Create("JOC_Bonnie_Spawn", nextSpawn, 1, JOC.AI.Bonnie.Spawn)
end

function JOC.AI.Bonnie.Stop()
    active = false
    timer.Remove("JOC_Bonnie_Spawn")
    timer.Remove("JOC_Bonnie_Despawn")
    JOC.AI.Bonnie.Despawn(false)
end

-- API: Trigger Door-Punish Jumpscare (Called by door opening)
function JOC.AI.Bonnie.TriggerChase(ply)
    if JOC.FailStateTriggered or not active or not IsValid(npcEnt) or isAttacking then return end
    if (npcEnt.JOC_ActionLockUntil or 0) > CurTime() then return end

    isAttacking = true
    timer.Remove("JOC_Bonnie_Despawn")
    npcEnt.JOC_IsChasing = false

    -- Move Bonnie to an in-your-face threshold first so the player sees the attack.
    local targetPos, targetAng
    if currentPathName == "Left" then
        targetPos = Vector(248.907959, -247.958664, 65.031250)
        targetAng = Angle(0, -180, 0)
    elseif currentPathName == "Right" then
        targetPos = Vector(-44.523098, -279.406189, 65.031250)
        targetAng = Angle(0, 0, 0)
    else
        targetPos = Vector(123.935226, -277.567322, 65.031250)
        targetAng = Angle(0, 90, 0)
    end

    local moveSeq = npcEnt:LookupSequence("walk")
    if moveSeq and moveSeq ~= -1 then
        npcEnt:ResetSequence(moveSeq)
        npcEnt:SetCycle(0)
        npcEnt:SetPlaybackRate(1.2)
    end

    GlideTo(npcEnt, targetPos, targetAng, 0.7, function()
        if not IsValid(npcEnt) then return end

        npcEnt.JOC_ActionLockUntil = CurTime() + 1.6

        -- Keep camera-specific scare feedback in sync with the door punish sequence.
        net.Start("JOC_Bonnie_AttackStart")
        net.Broadcast()

        -- Use entity-native jumpscare flow in DrGBase coroutine context.
        if IsValid(ply) and npcEnt.JumpscareEntity and npcEnt.CallInCoroutine then
            npcEnt:CallInCoroutine(function(self, victim)
                if IsValid(self) and IsValid(victim) then
                    self:JumpscareEntity(victim)
                end
            end, ply)
        elseif JOC.TriggerGlobalJumpscare then
            -- Safety fallback if coroutine API is unavailable.
            JOC.TriggerGlobalJumpscare("BonnieDoor", npcEnt, nil, 1.0)
        end

        -- End the round after Bonnie's entity jumpscare has had time to play.
        timer.Simple(1.35, function()
            if not JOC.RoundEnding and JOC.TriggerGlobalJumpscare then
                JOC.TriggerGlobalJumpscare("BonnieDoor", npcEnt, nil, 0)
            end
        end)
    end)
end

-- Hooks
hook.Add("JOC_GameStart", "JOC_AI_Bonnie_Start", function() JOC.AI.Bonnie.Start() end)
hook.Add("JOC_GameStop", "JOC_AI_Bonnie_Stop", function() JOC.AI.Bonnie.Stop() end)

-- Net Handler: Player Looked At Bonnie
net.Receive("JOC_Bonnie_LookedAt", function(len, ply)
    if JOC.FailStateTriggered or not active or not IsValid(npcEnt) or isAttacking or npcEnt.JOC_IsChasing then 
        return 
    end
    if (npcEnt.JOC_ActionLockUntil or 0) > CurTime() then return end
    
    isAttacking = true
    npcEnt.JOC_IsChasing = true
    
    -- Stop the auto-despawn timer so it doesn't kill Bonnie during the animation
    timer.Remove("JOC_Bonnie_Despawn")
    
    -- 1. Trigger Attack Animation / "Jumpscare"
    -- Get duration to match camera break exactly
    local duration = ForceSequenceLocked(npcEnt, "jumpscare", 2.0, 1.0)
    npcEnt.JOC_ActionLockUntil = CurTime() + duration
    
    print("[JOC] Player " .. ply:Nick() .. " detected Bonnie at " .. (currentPathName or "unknown") .. ". Playing animation (" .. math.Round(duration, 2) .. "s)")

    local camToBreak = JOC.AI.Bonnie.CameraMap[currentPathName] or 0
    
    -- Stage 1: Broadcast Jumpscare Sound Immediately (Attached to Bonnie, Muffled)
    if IsValid(npcEnt) then
        npcEnt:EmitSound("tjoc/xscream.ogg", 75, 95, 0.85, CHAN_AUTO, 0, 31)
    end
    
    net.Start("JOC_Bonnie_AttackStart")
    net.Broadcast()

    -- 2. Delay the actual "Break" and "Despawn" to match animation end
    timer.Simple(duration, function()
        if not IsValid(npcEnt) then 
            isAttacking = false
            return 
        end
        
        print("[JOC] Animation Finished. Despawning Bonnie and breaking camera " .. camToBreak)
        
        -- A. Despawn Bonnie
        JOC.AI.Bonnie.Despawn(true) 
        isAttacking = false
        
        -- A. Emit Punch Sound (Attached to Bonnie, Muffled)
        if IsValid(npcEnt) then
            npcEnt:EmitSound("tjoc/sfx_punch.ogg", 75, 100, 0.85, CHAN_AUTO, 0, 31)
        end

        -- B. Broadcast camera break event (Stage 2: Blackout)
        net.Start("JOC_Bonnie_LookedAt") 
        net.WriteInt(camToBreak, 4)
        net.Broadcast()
        
        -- Trigger Phone Logic (First Attack/Break)
        if JOC.Phone and JOC.Phone.TriggerBonnieCall then
            JOC.Phone.TriggerBonnieCall()
        end
    end)
end)
