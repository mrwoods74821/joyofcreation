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
        
        -- Cleanup animation tick hook from LockdownAI
        if ent.JOC_AnimHookID then
            hook.Remove("Think", ent.JOC_AnimHookID)
            ent.JOC_AnimHookID = nil
        end
        
        -- Locomotor Reset
        ent:SetVelocity(Vector(0, 0, 0))
        if ent.loco and ent.loco.ClearStuck then ent.loco:ClearStuck() end

        ent.JOC_IsChasing = true
        isLeaving = false
        ent:SetPlaybackRate(1.0)
        ent:ResetSequenceInfo()
        
        -- Target nearest player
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
    end

    -- CENTER DOOR EXCEPTION: Instant Unlock
    if currentPathName == "Center" then
        print("[JOC] Foxy at Center: Instant Unlock.")
        RestoreLogic()
        return
    end

    -- SIDE DOORS: Smooth Walking Glide
    print("[JOC] Foxy at " .. (currentPathName or "Side") .. ": Gliding to threshold.")
    local targetPos = Vector(-44.523098, -279.406189, 65.031250)
    local targetAng = Angle(0, 0, 0)
    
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
    if not active then return end
    
    local allSpots = {"Right", "Center", "Left"}
    local validSpots = {}
    
    for _, s in ipairs(allSpots) do
        local camID = JOC.AI.Foxy.CameraMap[s]
        
        -- CRITICAL: Unified Room Occupancy Check
        local occupant = JOC.AI.GetRoomOccupant and JOC.AI.GetRoomOccupant(s)
        local doorBusy = (JOC.Doors and JOC.Doors.IsDoorBusy and JOC.Doors.IsDoorBusy(s))

        -- Visibility Constraint (Bug 4)
        local doorName = nil
        if s == "Left" then doorName = "lr_doorleft"
        elseif s == "Center" then doorName = "lr_doubledoor1"
        elseif s == "Right" then doorName = "lr_doorright" end
        
        local doorEnt = JOC.Doors.GetDoorByName(doorName)
        local doorOpen = doorEnt and not JOC.Doors.IsDoorFullyClosed(doorEnt)

        if occupant then
             print("[JOC] Skipping Foxy spawn at " .. s .. " - " .. occupant .. " is there.")
        elseif doorBusy then
             print("[JOC] Skipping Foxy spawn at " .. s .. " - Door is busy.")
        elseif doorOpen then
             print("[JOC] Skipping Foxy spawn at " .. s .. " - Door is OPEN.")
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
    
    if scheduleNext and active then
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

-- API: Get Current Room
function JOC.AI.Foxy.GetCurrentRoom()
    return currentPathName
end

-- Lifecycle
function JOC.AI.Foxy.Start()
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

-- API: Trigger Chase Sequence (Called by door opening)
function JOC.AI.Foxy.TriggerChase(ply)
    if not active or not IsValid(npcEnt) or npcEnt.JOC_IsLeaving then return end
    
    -- Despawn Freddy if he's active
    if JOC.AI.Freddy and JOC.AI.Freddy.Despawn then
        JOC.AI.Freddy.Despawn()
    end
    
    print("[JOC] Foxy Chase Triggered (5s delay).")
    
    -- Stop despawn timer immediately
    timer.Remove("JOC_Foxy_Despawn")
    
    -- RED EYES & LIGHTS IMMEDIATELY
    npcEnt:SetNW2Float("Foxy_ChaseMode", 2)
    if IsValid(npcEnt.FL_ENT) then 
        npcEnt.FL_ENT:SetKeyValue("lightcolor", "255 0 0 255") 
        npcEnt.FL_ENT:Input("TurnOn") 
    end
    if IsValid(npcEnt.DL_ENT) then 
        npcEnt.DL_ENT:SetKeyValue("_light", "255 0 0 255") 
        npcEnt.DL_ENT:Input("TurnOn")
    end
    
    -- Interaction Animation Immediately during delay
    local seqID = npcEnt:LookupSequence("jumpscare")
    if seqID and seqID ~= -1 then
        npcEnt.AutomaticFrameAdvance = true
        npcEnt:ResetSequence(seqID)
        npcEnt:SetCycle(0)
        npcEnt:SetPlaybackRate(1.0)
    end
    
    -- 1-Second Window to Run
    timer.Simple(1, function()
        if not IsValid(npcEnt) then return end
        
        -- Unlock AI
        UnlockAI(npcEnt)
    end)
end

hook.Add("JOC_GameStart", "JOC_AI_Foxy_Start", function() JOC.AI.Foxy.Start() end)
hook.Add("JOC_GameStop", "JOC_AI_Foxy_Stop", function() JOC.AI.Foxy.Stop() end)

-- Net Handler: Player Looked At Foxy
net.Receive("JOC_Foxy_LookedAt", function(len, ply)
    if not active or not IsValid(npcEnt) or npcEnt.JOC_IsLeaving or npcEnt.JOC_IsChasing then return end
    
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

    -- 1. Play Jumpscare Animation
    local seq = npcEnt:LookupSequence("jumpscare")
    if seq and seq ~= -1 then
        npcEnt.AutomaticFrameAdvance = true
        npcEnt:ResetSequence(seq)
        npcEnt:SetCycle(0)
        npcEnt:SetPlaybackRate(1.0)
    end

    -- 2. Broadcast Scream (Global/Camera-local)
    net.Start("JOC_Foxy_Scream")
    net.Broadcast()
    
        -- Broadcast Localized Static AFTER initial startle (1s delay)
    timer.Simple(1.0, function()
        if not IsValid(npcEnt) then return end
        
        local camID = JOC.AI.Foxy.CameraMap[currentPathName] or 0
        net.Start("JOC_Static_Effect")
        net.WriteInt(camID, 4) -- Target Camera
        net.WriteFloat(2.5) -- Duration
        net.WriteString("Foxy") -- Special Type (Black Background + Broken Sounds)
        net.Broadcast()
        
        -- FOXY DISAPPEARS 1s after static starts (t=2.0s total)
        timer.Simple(1.0, function()
            if not IsValid(npcEnt) then return end
            
            -- Play World Move Sound at his position
            npcEnt:EmitSound("tjoc/animatronics/foxy/SFX_Office_FoxyMove.ogg", 100, 100, 1, CHAN_AUTO, 0, 31)
            
            JOC.AI.Foxy.Despawn(true)
        end)

        -- Broadcast Movement "Static Blast" sound exactly when static ends (2.5s)
        timer.Simple(2.5, function()
             net.Start("JOC_AI_Movement")
             net.WriteInt(camID, 4)
             net.Broadcast()
        end)
    end)
end)
