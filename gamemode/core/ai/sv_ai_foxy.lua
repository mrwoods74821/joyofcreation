-- Foxy Analysis & Logic
JOC = JOC or {}
JOC.AI = JOC.AI or {}
JOC.AI.Foxy = {}

JOC.AI.Foxy.Class = "npc_drg_ignited_foxy"

-- Shares positions with Bonnie
JOC.AI.Foxy.Positions = {
    ["Right"] = { pos = Vector(-151.905533, -292.697479, 65.031250), ang = Angle(0, 50, 0) },
    ["Center"] = { pos = Vector(117.810463, -399.656158, 64.031250), ang = Angle(0, 130, 0) },
    ["Left"] = { pos = Vector(395.108307, -271.772583, 64.031250), ang = Angle(0, 150, 0) }
}

-- Camera Mapping (Name -> ID)
JOC.AI.Foxy.CameraMap = {
    ["Center"] = 0,
    ["Left"] = 1,
    ["Right"] = 2
}

-- State
local currentPathName = nil
local npcEnt = nil
local active = false
local isLeaving = false

-- Networking
if SERVER then
    util.AddNetworkString("JOC_Foxy_LookedAt") -- From client: "I've stared for 3s"
    util.AddNetworkString("JOC_Foxy_State")    -- To client: "Foxy is here"
    util.AddNetworkString("JOC_Foxy_UpdateChaseMode") -- Eye color sync
    util.AddNetworkString("JOC_Static_Effect") -- Camera static lock
    util.AddNetworkString("JOC_Foxy_Scream")   -- Broadcasted scream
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
        print("[JOC] Foxy AI Restoration Complete.")
        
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
        isLeaving = false
        ent.HasStopped = false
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
                print("[JOC] Foxy AI Unlocked and Targeted: " .. nearest:Nick())
            end
        end)
    end

    -- CENTER DOOR EXCEPTION: Instant Unlock
    if currentPathName == "Center" then
        print("[JOC] Foxy at Center: Instant Unlock.")
        RestoreLogic()
        return
    end

    -- SIDE DOORS: side-correct glide thresholds
    print("[JOC] Foxy at " .. (currentPathName or "Side") .. ": Gliding to threshold.")
    local targetPos, targetAng
    if currentPathName == "Left" then
        targetPos = Vector(248.907959, -247.958664, 65.031250)
        targetAng = Angle(0, -180, 0)
    else -- Right
        targetPos = Vector(-44.523098, -279.406189, 65.031250)
        targetAng = Angle(0, 0, 0)
    end
    
    -- Set Run Animation for the glide
    local runSeq = ent:LookupSequence("run2")
    if runSeq and runSeq ~= -1 then
        ent:ResetSequence(runSeq)
        ent:SetCycle(0)
        ent:SetPlaybackRate(1.2)
    end

    GlideTo(ent, targetPos, targetAng, 0.8, RestoreLogic)
end



-- Logic: Spawn Foxy
function JOC.AI.Foxy.Spawn()
    if not active or JOC.FailStateTriggered then return end
    
    local allSpots = {"Right", "Center", "Left"}
    local validSpots = {}
    
    for _, s in ipairs(allSpots) do
        local camID = JOC.AI.Foxy.CameraMap[s]
        
        -- Occupancy policy:
        -- - Bonnie/Foxy cannot stack on each other
        -- - Foxy may share Freddy's camera unless Freddy is already at stage 3 on that side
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
             print("[JOC] Skipping Foxy spawn at " .. s .. " - " .. occupant .. " is there.")
        elseif blockedByFreddyStage3 or not canUseRoom then
             print("[JOC] Skipping Foxy spawn at " .. s .. " - Freddy is already stage 3 there.")
        elseif doorBusy then
             print("[JOC] Skipping Foxy spawn at " .. s .. " - Door is busy.")
        elseif not sideClosed then
             print("[JOC] Skipping Foxy spawn at " .. s .. " - Door is NOT fully closed.")
        else
            table.insert(validSpots, s)
        end
    end
    
    local chosen = validSpots[math.random(1, #validSpots)]
    
    -- If no valid spots, retry in 5s
    if #validSpots == 0 then
        print("[JOC] Foxy Spawn Deferred: All doors are OPEN. Retrying in 5s.")
        timer.Create("JOC_Foxy_Spawn", 5, 1, JOC.AI.Foxy.Spawn)
        return
    end
    
    -- Claim Room IMMEDIATELY
    if JOC.AI.ClaimRoom then
        JOC.AI.ClaimRoom(chosen, "Foxy")
        print("[JOC] Foxy claimed room: " .. chosen) -- Debug log
    end
    
    if IsValid(npcEnt) then npcEnt:Remove() end
    
    currentPathName = chosen
    local data = JOC.AI.Foxy.Positions[chosen]
    
    print("[JOC] Foxy Spawning at " .. chosen)
    
    npcEnt = ents.Create(JOC.AI.Foxy.Class)
    if IsValid(npcEnt) then
        npcEnt:Spawn()
        npcEnt:Activate()
        npcEnt:SetNW2Float("Foxy_ChaseMode", 1) -- RESTORE: Needed for eye sprites/lights in NPC script
        LockdownAI(npcEnt)
        
        local finalPos = SnapToGround(npcEnt, data.pos)
        npcEnt:SetPos(finalPos)
        npcEnt:SetAngles(data.ang)
        SetLockedIdleAnimation(npcEnt)

        
        -- Tell Client
        net.Start("JOC_Foxy_State")
        net.WriteInt(JOC.AI.Foxy.CameraMap[chosen] or 0, 4)
        net.WriteEntity(npcEnt)
        net.Broadcast()
        
        -- Trigger Monitor Static Switch Effect (On Spawn)
        net.Start("JOC_AI_Movement")
        net.WriteInt(JOC.AI.Foxy.CameraMap[chosen] or 0, 4)
        net.Broadcast()
        
        -- Play Appearance Sounds (Bonk + Snarl)
        local bonk = "tjoc/animatronics/foxy/SFX_FoxyBonk_" .. math.random(1, 3) .. ".ogg"
        local snarl = "tjoc/animatronics/foxy/SFX_FoxySnarl_" .. math.random(1, 2) .. ".ogg"
        
        npcEnt:EmitSound(bonk, 85, 100, 1, CHAN_AUTO, 0, 31)
        timer.Simple(0.8, function()
            if IsValid(npcEnt) then
                npcEnt:EmitSound(snarl, 85, 95, 1, CHAN_AUTO, 0, 31)
            end
        end)
        
        timer.Create("JOC_Foxy_Despawn", math.random(40, 80), 1, function()
            if IsValid(npcEnt) and not npcEnt.JOC_IsLeaving then
                JOC.AI.Foxy.Despawn(true)
            end
        end)

        -- NEW: Foxy Auto-Chase Timer
        timer.Create("JOC_Foxy_AutoChase", 30, 1, function()
            if IsValid(npcEnt) and not npcEnt.JOC_IsLeaving and not npcEnt.JOC_IsChasing then
                print("[JOC] Foxy was ignored too long! Forcing chase...")
                
                -- Find the door for the current room
                local doorName = nil
                local s = currentPathName
                if s == "Left" then doorName = "lr_doorleft"
                elseif s == "Center" then doorName = "lr_doubledoor1"
                elseif s == "Right" then doorName = "lr_doorright" end
                
                local doorEnt = JOC.Doors.GetDoorByName(doorName)
                if IsValid(doorEnt) then
                    JOC.Doors.ForceOpen(doorEnt)
                end
                
                -- Trigger Chase
                local plys = player.GetHumans()
                if #plys > 0 then
                    JOC.AI.Foxy.TriggerChase(plys[1])
                end
            end
        end)
    end
end

-- Logic: Despawn Foxy
function JOC.AI.Foxy.Despawn(scheduleNext)
    -- Enforce strict closed-door visibility rule for disappear transitions
    if currentPathName and JOC.Doors and JOC.Doors.IsDoorSideStrictlyClosed and not JOC.Doors.IsDoorSideStrictlyClosed(currentPathName) then
        timer.Create("JOC_Foxy_DespawnRetry", 0.15, 1, function()
            JOC.AI.Foxy.Despawn(scheduleNext)
        end)
        return
    end

    print("[JOC] Foxy Despawning. ScheduleNext: " .. tostring(scheduleNext))
    
    if IsValid(npcEnt) then 
        timer.Remove("JOC_Glitch_" .. npcEnt:EntIndex())
        timer.Remove("JOC_Foxy_AutoChase")
        
        -- Reset Eyes & Lights to White before removal (as requested)
        npcEnt:SetNW2Float("Foxy_ChaseMode", 1)
        if IsValid(npcEnt.FL_ENT) then npcEnt.FL_ENT:SetKeyValue("lightcolor", "255 255 255 255") end
        if IsValid(npcEnt.DL_ENT) then npcEnt.DL_ENT:SetKeyValue("_light", "255 255 255 255") end
        
        npcEnt:Remove() 
    end
    
    -- Release Room
    if currentPathName and JOC.AI.ReleaseRoom then
        JOC.AI.ReleaseRoom(currentPathName)
    end
    
    npcEnt = nil
    currentPathName = nil
    if IsValid(npcEnt) then npcEnt.JOC_IsLeaving = false end
    
    net.Start("JOC_Foxy_State")
    net.WriteInt(-1, 4)
    net.WriteEntity(NULL)
    net.Broadcast()
    
    if scheduleNext and active and not JOC.FailStateTriggered then
        local params = JOC.GetCurrentPhaseParams()
        local spawnRange = params.FoxySpawn or {50, 100}
        local nextSpawn = math.random(spawnRange[1], spawnRange[2])
        
        print("[JOC] Foxy next spawn in " .. nextSpawn .. "s (Phase-scaled)")
        timer.Create("JOC_Foxy_Spawn", nextSpawn, 1, JOC.AI.Foxy.Spawn)
    end
end

-- API: For Death Logic
function JOC.AI.Foxy.IsAtDoor(doorEnt)
    if not IsValid(npcEnt) or not currentPathName then return false end
    
    -- Strict check: Is this door on our assigned side?
    local doorSide = JOC.Doors.GetDoorSide(doorEnt)
    if doorSide and doorSide == currentPathName then
        return true
    end

    -- Fallback distance check
    return doorEnt:GetPos():DistToSqr(npcEnt:GetPos()) < 200 * 200
end

-- API: Block door interaction while Foxy is in break/retreat/chase animation windows at this door
function JOC.AI.Foxy.IsBusyAtDoor(doorEnt)
    if not IsValid(npcEnt) or not currentPathName then return false end

    local doorSide = JOC.Doors.GetDoorSide(doorEnt)
    if not doorSide or doorSide ~= currentPathName then return false end

    if npcEnt.JOC_IsLeaving then return true end
    if npcEnt.JOC_IsChasing then return true end
    if (npcEnt.JOC_ActionLockUntil or 0) > CurTime() then return true end

    return false
end

-- API: Get Current Room
function JOC.AI.Foxy.GetCurrentRoom()
    return currentPathName
end

-- Lifecycle
function JOC.AI.Foxy.Start()
    if JOC.FailStateTriggered then return end
    -- Foxy now starts immediately for testing

    active = true
    isLeaving = false
    JOC.AI.Foxy.Despawn(false)
    
    local params = JOC.GetCurrentPhaseParams()
    local spawnRange = params.FoxySpawn or {50, 100}
    local nextSpawn = math.random(spawnRange[1], spawnRange[2])
    
    print("[JOC] Foxy AI Started. First spawn in " .. nextSpawn .. "s")
    timer.Create("JOC_Foxy_Spawn", nextSpawn, 1, JOC.AI.Foxy.Spawn)
end

function JOC.AI.Foxy.Stop()
    active = false
    timer.Remove("JOC_Foxy_Spawn")
    timer.Remove("JOC_Foxy_Despawn")
    JOC.AI.Foxy.Despawn(false)
end

-- API: Trigger Door-Punish Jumpscare (Called by door opening)
function JOC.AI.Foxy.TriggerChase(ply)
    if JOC.FailStateTriggered or not active or not IsValid(npcEnt) or npcEnt.JOC_IsLeaving then return end
    if (npcEnt.JOC_ActionLockUntil or 0) > CurTime() then return end

    npcEnt.JOC_IsLeaving = true
    npcEnt.JOC_IsChasing = false
    timer.Remove("JOC_Foxy_Despawn")
    timer.Remove("JOC_Foxy_AutoChase")

    -- Keep red-eye presentation for door punish sequence.
    npcEnt:SetNW2Float("Foxy_ChaseMode", 2)
    if IsValid(npcEnt.FL_ENT) then
        npcEnt.FL_ENT:SetKeyValue("lightcolor", "255 0 0 255")
        npcEnt.FL_ENT:Input("TurnOn")
    end
    if IsValid(npcEnt.DL_ENT) then
        npcEnt.DL_ENT:SetKeyValue("_light", "255 0 0 255")
        npcEnt.DL_ENT:Input("TurnOn")
    end

    -- Move Foxy to the door threshold first.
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

    local runSeq = npcEnt:LookupSequence("run2")
    if not runSeq or runSeq == -1 then
        runSeq = npcEnt:LookupSequence("walk")
    end
    if runSeq and runSeq ~= -1 then
        npcEnt:ResetSequence(runSeq)
        npcEnt:SetCycle(0)
        npcEnt:SetPlaybackRate(1.25)
    end

    GlideTo(npcEnt, targetPos, targetAng, 0.65, function()
        if not IsValid(npcEnt) then return end

        npcEnt.JOC_ActionLockUntil = CurTime() + 1.6

        -- Camera/audio sting while Foxy attacks.
        net.Start("JOC_Foxy_Scream")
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
            JOC.TriggerGlobalJumpscare("FoxyDoor", npcEnt, nil, 1.0)
        end

        -- End the round after Foxy's entity jumpscare has had time to play.
        timer.Simple(1.35, function()
            if not JOC.RoundEnding and JOC.TriggerGlobalJumpscare then
                JOC.TriggerGlobalJumpscare("FoxyDoor", npcEnt, nil, 0)
            end
        end)
    end)
end

hook.Add("JOC_GameStart", "JOC_AI_Foxy_Start", function() JOC.AI.Foxy.Start() end)
hook.Add("JOC_GameStop", "JOC_AI_Foxy_Stop", function() JOC.AI.Foxy.Stop() end)

-- Net Handler: Player Looked At Foxy
net.Receive("JOC_Foxy_LookedAt", function(len, ply)
    if JOC.FailStateTriggered or not active or not IsValid(npcEnt) or npcEnt.JOC_IsLeaving or npcEnt.JOC_IsChasing then return end
    if (npcEnt.JOC_ActionLockUntil or 0) > CurTime() then return end
    
    npcEnt.JOC_IsLeaving = true
    npcEnt.JOC_IsChasing = true
    timer.Remove("JOC_Foxy_Despawn")
    timer.Remove("JOC_Foxy_AutoChase")
    
    print("[JOC] Foxy retreat triggered by " .. ply:Nick())
    
    -- Turn Eyes & Lights RED
    npcEnt:SetNW2Float("Foxy_ChaseMode", 2)
    if IsValid(npcEnt.FL_ENT) then 
        npcEnt.FL_ENT:SetKeyValue("lightcolor", "255 0 0 255") 
        npcEnt.FL_ENT:Input("TurnOn") -- Ensure they are on
    end
    if IsValid(npcEnt.DL_ENT) then 
        npcEnt.DL_ENT:SetKeyValue("_light", "255 0 0 255") 
        npcEnt.DL_ENT:Input("TurnOn")
    end

    -- 1. Play retreat animation once (forced lock to prevent default override)
    local retreatAnimLock = ForceSequenceLocked(npcEnt, "lightscare", 1.2, 1.0)
    npcEnt.JOC_ActionLockUntil = CurTime() + retreatAnimLock

    -- 2. Broadcast Scream (Global/Camera-local)
    net.Start("JOC_Foxy_Scream")
    net.Broadcast()
    
    -- Broadcast Localized Static with a 1s delay after trigger.
    local camID = JOC.AI.Foxy.CameraMap[currentPathName] or 0
    timer.Simple(1.0, function()
        if not active then return end
        net.Start("JOC_Static_Effect")
        net.WriteInt(camID, 4) -- Target Camera
        net.WriteFloat(2.0) -- Duration
        net.WriteString("Foxy") -- Special Type (Black Background + Broken Sounds)
        net.Broadcast()
    end)
    
    -- FOXY DISAPPEARS 1s after looked-at trigger (independent of animation-finish timing).
    timer.Simple(1.0, function()
        if not IsValid(npcEnt) then return end
        
        -- Play World Move Sound at his position
        npcEnt:EmitSound("tjoc/animatronics/foxy/SFX_Office_FoxyMove.ogg", 100, 100, 1, CHAN_AUTO, 0, 31)
        
        JOC.AI.Foxy.Despawn(true)
    end)

    -- Broadcast Movement "Static Blast" sound exactly when delayed static ends (1.0s delay + 2.0s static)
    timer.Simple(3.0, function()
         net.Start("JOC_AI_Movement")
         net.WriteInt(camID, 4)
         net.Broadcast()
    end)
end)
