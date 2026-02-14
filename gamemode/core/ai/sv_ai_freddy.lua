-- Freddy Analysis & Logic
JOC = JOC or {}
JOC.AI = JOC.AI or {}
JOC.AI.Freddy = {}

-- NPC Class
JOC.AI.Freddy.Class = "npc_drg_ignited_freddy"

-- Sounds
JOC.AI.Freddy.LaughSounds = {
    "tjoc/animatronics/freddy/SFX_Office_FreddyLaugh_1.ogg",
    "tjoc/animatronics/freddy/SFX_Office_FreddyLaugh_2.ogg",
    "tjoc/animatronics/freddy/SFX_Office_FreddyLaugh_3.ogg",
    "tjoc/animatronics/freddy/SFX_Office_FreddyLaugh_4.ogg"
}

-- Movement Paths
JOC.AI.Freddy.Paths = {
    ["Left"] = {
        { pos = Vector(146.459442, -717.750061, 65.031250), ang = Angle(0, 90, 0) },
        { pos = Vector(160.923767, -488.733215, 65.031250), ang = Angle(0, 80, 0) },
        { pos = Vector(170.0, -250.0, 65.031250), ang = Angle(0, 0, 0) }
    },
    ["Right"] = {
        { pos = Vector(-146.459442, -717.750061, 65.031250), ang = Angle(0, 90, 0) },
        { pos = Vector(-160.923767, -488.733215, 65.031250), ang = Angle(0, 100, 0) },
        { pos = Vector(-170.0, -250.0, 65.031250), ang = Angle(0, 180, 0) }
    },
    ["Center"] = {
        { pos = Vector(0, -717.0, 65.031250), ang = Angle(0, 90, 0) },
        { pos = Vector(0, -488.0, 65.031250), ang = Angle(0, 90, 0) },
        { pos = Vector(0, -250.0, 65.031250), ang = Angle(0, 90, 0) }
    }
}

-- Camera Mapping
JOC.AI.Freddy.CameraMap = {
    ["Center"] = 0,
    ["Left"] = 1,
    ["Right"] = 2
}

local currentPathName = nil
local currentStage = 0
JOC.AI.Freddy.npcEnt = nil
local active = false

-- Networking
if SERVER then
    util.AddNetworkString("JOC_AI_Movement")
end

-- Helper: Snap to Ground
local function SnapToGround(ent, pos)
    local tr = util.TraceLine({
        start = pos + Vector(0, 0, 50),
        endpos = pos - Vector(0, 0, 200),
        filter = ent,
        mask = MASK_SOLID_BRUSHONLY
    })
    
    if tr.Hit then
        return tr.HitPos
    end
    return pos
end

-- Helper: Lockdown AI (Using DrGBase Official Method)
local function LockdownAI(ent)
    if not IsValid(ent) then return end
    
    -- Use DrGBase's official AI disable method
    ent:DisableAI()
    
    -- Immobilize physically - CRITICAL for freezing movement
    ent:SetMoveType( MOVETYPE_NONE )
    ent:SetVelocity( vector_origin )
    ent:SetNotSolid( true )
    ent:SetCollisionGroup( COLLISION_GROUP_WORLD )
    
    -- Clear any existing target
    ent:SetEnemy( nil )
    
    -- Prevent npc_drg_ignited_freddy.lua from overriding sequences
    ent.HasStopped = true
    
    ent:DrawShadow( false )
    
    if ent.StopMoving then ent:StopMoving() end
    -- REMOVED: ent:DropToFloor() -- This was likely causing the position issues
end

-- Helper: Unlock AI (Restore for Chase Mode - Using DrGBase Official Method)
local function UnlockAI(ent)
    if not IsValid(ent) then return end
    
    print("[JOC] Unlocking Freddy AI...")
    
    -- Use DrGBase's official AI enable method
    ent:EnableAI()
    
    -- Restore movement and collision
    ent:SetMoveType(MOVETYPE_STEP)
    ent:SetNotSolid(false)
    ent:SetCollisionGroup(COLLISION_GROUP_NPC)
    ent:DrawShadow(true)
    
    -- Animation Cleanup
    ent.HasStopped = false
    ent:SetPlaybackRate(1.0)
    ent:ResetSequenceInfo()
    
    -- Force break the idle3 loop by setting to walk
    local walkSeq = ent:LookupSequence("walk")
    if walkSeq and walkSeq ~= -1 then
        ent:ResetSequence(walkSeq)
    end
    
    -- Target first available player
    local plys = player.GetHumans()
    if #plys > 0 then
        ent:SetEnemy(plys[1])
        print("[JOC] Freddy AI Unlocked and Targeted: " .. plys[1]:Nick())
        
        -- Nudge the NPC to wake up DrGBase's internal logic
        if ent.Jump then ent:Jump() end
    end
end

-- Helper: Anim Glitch Timer
local function StartGlitchTimer(ent)
    if not IsValid(ent) or JOC.FailStateTriggered then return end
    
    local delay = math.random(10, 30)
    timer.Simple(delay, function()
        if not IsValid(ent) or not active or JOC.FailStateTriggered then return end
        
        local sounds = {
            "tjoc/animatronics/freddy/SFX_Office_AnimGlitchShort.ogg",
            "tjoc/animatronics/freddy/SFX_Office_AnimGlitchLong.ogg"
        }
        local snd = table.Random(sounds)
        -- Level 75 = NPC standard, audible within ~200-300 units
        ent:EmitSound(snd, 75, 100, 0.8, CHAN_AUTO, 0, 31) -- Muffled DSP 31
        
        StartGlitchTimer(ent) -- Loop
    end)
end

-- Logic: Move to Next Stage
function JOC.AI.Freddy.Move()
    if not active or not currentPathName or JOC.FailStateTriggered then return end
    
    local pathData = JOC.AI.Freddy.Paths[currentPathName]
    if not pathData then return end
    
    local nextStage = currentStage + 1
    
    -- If reached the door (Stage 3) and stayed too long, trigger a random path reset
    if currentStage >= 3 then
        local rnd = math.random()
        if rnd > 0.4 then
            print("[JOC] Freddy giving up on " .. currentPathName .. ". Restarting...")
            if JOC.AI.ReleaseRoom then JOC.AI.ReleaseRoom(currentPathName) end
            JOC.AI.Freddy.Start()
            return
        end
    end
    
    -- Stage progression
    if nextStage > 3 then 
        nextStage = 3 -- Stay at door
    end
    currentStage = nextStage
    JOC.AI.Freddy.CurrentStage = currentStage
    
    local stageData = pathData[currentStage]
    if not stageData then return end
    
    print("[JOC] Freddy Moving to Stage " .. currentStage .. " (" .. currentPathName .. ")")
    
    -- Notify Clients of Camera Movement
    local camID = JOC.AI.Freddy.CameraMap[currentPathName]
    if camID then
        JOC.AI.Freddy.CurrentCameraID = camID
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
        
        StartGlitchTimer(JOC.AI.Freddy.npcEnt)
    end
    
    -- Teleport to new position
    local finalPos = SnapToGround(JOC.AI.Freddy.npcEnt, stageData.pos)
    JOC.AI.Freddy.npcEnt:SetPos(finalPos)
    JOC.AI.Freddy.npcEnt:SetAngles(stageData.ang)
    
    -- CRITICAL: Ensure AI remains locked during normal gameplay
    -- AI should only be unlocked during the final chase sequence
    LockdownAI(JOC.AI.Freddy.npcEnt)
    
    -- Randomize Idle Animation
    local idles = {"idle", "idle2", "idle3"}
    local chosenSeq = table.Random(idles)
    local seqID = JOC.AI.Freddy.npcEnt:LookupSequence(chosenSeq)
    if seqID and seqID ~= -1 then
        JOC.AI.Freddy.npcEnt:ResetSequence(seqID)
    end
    
    -- Move Laugh Snd (Except first spawn)
    if not JOC.AI.Freddy.npcEnt._JOC_FirstSpawn then
        local laughSnd = table.Random(JOC.AI.Freddy.LaughSounds)
        JOC.AI.Freddy.npcEnt:EmitSound(laughSnd, 75, 90, 0.85, CHAN_AUTO, 0, 31) 
    else
        JOC.AI.Freddy.npcEnt._JOC_FirstSpawn = nil
    end
    
    -- Schedule next move
    local params = JOC.GetCurrentPhaseParams()
    local moveRange = params.FreddyMove or {15, 30}
    local nextMoveTime = math.random(moveRange[1], moveRange[2])
    
    timer.Create("JOC_Freddy_MoveTimer", nextMoveTime, 1, JOC.AI.Freddy.Move)
    print("[JOC] Freddy - Next move in " .. nextMoveTime .. "s")
end

-- Logic: Start AI
function JOC.AI.Freddy.Start()
    active = true
    currentStage = 0
    JOC.AI.Freddy.CurrentStage = 0
    
    -- Pick a random path that isn't occupied
    local paths = {"Left", "Right", "Center"}
    table.Shuffle(paths)
    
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
    local delay = math.random(params.FreddyMove[1], params.FreddyMove[2])
    
    print("[JOC] Freddy Initial Spawn in " .. delay .. "s")
    
    timer.Create("JOC_Freddy_StartTimer", delay, 1, function()
        if active then 
            if IsValid(JOC.AI.Freddy.npcEnt) then JOC.AI.Freddy.npcEnt._JOC_FirstSpawn = true end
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
            JOC.AI.Freddy.npcEnt.DL_ENT:Input("TurnOn") 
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

-- Logic: Stop AI (Despawn)
function JOC.AI.Freddy.Stop()
    active = false
    if timer.Exists("JOC_Freddy_MoveTimer") then timer.Remove("JOC_Freddy_MoveTimer") end
    if timer.Exists("JOC_Freddy_StartTimer") then timer.Remove("JOC_Freddy_StartTimer") end
    if timer.Exists("JOC_Freddy_FailFlicker") then timer.Remove("JOC_Freddy_FailFlicker") end
    
    if IsValid(JOC.AI.Freddy.npcEnt) then
        JOC.AI.Freddy.npcEnt:Remove()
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
    JOC.AI.Freddy.Start()
end)

hook.Add("JOC_GameStop", "JOC_AI_Freddy_Stop", function()
    JOC.AI.Freddy.Stop()
end)

-- Flash Interaction Logic
hook.Add("JOC_Animatronic_Flashed", "JOC_AI_Freddy_Flash", function(ent)
    if not active or not IsValid(JOC.AI.Freddy.npcEnt) or JOC.FailStateTriggered then return end
    
    if currentStage < 3 then return end
    
    local doorName = ent:GetName() or "unknown"
    local expectedPath = nil
    if doorName == "lr_doorleft" then expectedPath = "Left"
    elseif doorName == "lr_doorright" then expectedPath = "Right"
    elseif doorName:find("doubledoor") then expectedPath = "Center" end

    if expectedPath ~= currentPathName then return end
    
    print("[JOC] Freddy Flashed! Retreating...")
    
    -- 1. Play scream sound
    JOC.AI.Freddy.npcEnt:EmitSound("tjoc/animatronics/freddy/SFX_Office_FreddyFlash.ogg", 120, 100, 1, CHAN_AUTO, 0)
    
    -- 2. Play Jumpscare Animation (Short)
    local seq = JOC.AI.Freddy.npcEnt:LookupSequence("jumpscare")
    if seq and seq ~= -1 then
        JOC.AI.Freddy.npcEnt:ResetSequence(seq)
        JOC.AI.Freddy.npcEnt:SetCycle(0)
        JOC.AI.Freddy.npcEnt:SetPlaybackRate(1.0)
        
        timer.Simple(0.5, function()
            if IsValid(JOC.AI.Freddy.npcEnt) then JOC.AI.Freddy.npcEnt:SetPlaybackRate(0) end
        end)
    end
    
    -- Retreat after flash
    timer.Simple(1.4, function()
        if not active or not IsValid(JOC.AI.Freddy.npcEnt) then return end
        
        if JOC.Doors and JOC.Doors.ForceClose then JOC.Doors.ForceClose(ent) end
        
        timer.Simple(0.3, function()
            if active and IsValid(JOC.AI.Freddy.npcEnt) then
                if JOC.AI.ReleaseRoom then JOC.AI.ReleaseRoom(currentPathName) end
                JOC.AI.Freddy.Start() 
            end
        end)
    end)
end)

-- Final Fail State Phase
function JOC.AI.Freddy.StartGenericFailState()
    if not JOC.FailStateTriggered then return end
    
    print("[JOC] Freddy Music Box Started")
    local ent = JOC.AI.Freddy.npcEnt
    if not IsValid(ent) then return end
    
    ent:EmitSound("tjoc/animatronics/freddy/freddy_musicbox.ogg", 85, 100, 1, CHAN_AUTO) 
    
    local timerID = "JOC_Freddy_FailFlicker"
    timer.Create(timerID, 0.02, 0, function()
        if not IsValid(ent) or not JOC.FailStateTriggered then
            timer.Remove(timerID)
            return
        end
        
        local rnd = math.random()
        local b = 0
        local on = true
        
        if rnd > 0.6 then b = math.Rand(1.0, 1.5)
        elseif rnd > 0.3 then b = math.Rand(0.3, 0.6)
        elseif rnd > 0.1 then b = math.Rand(0.05, 0.2)
        else b = 0 on = false end
        
        if IsValid(ent.FL_ENT) then
            if not on then ent.FL_ENT:Input("TurnOff") else 
                ent.FL_ENT:SetKeyValue("brightness", tostring(b))
                ent.FL_ENT:Input("TurnOn") 
            end
        end
        
        if IsValid(ent.DL_ENT) then
            if not on then ent.DL_ENT:Input("TurnOff") else 
                local colorStr = "255 255 255 " .. math.floor(b * 150)
                ent.DL_ENT:SetKeyValue("_light", colorStr)
                ent.DL_ENT:SetKeyValue("brightness", tostring(b * 0.5))
                ent.DL_ENT:Input("TurnOn")
            end
        end
    end)
    
    local raidDuration = math.random(5, 55)
    timer.Simple(raidDuration, function()
        if IsValid(ent) and JOC.FailStateTriggered then
            ent:StopSound("tjoc/animatronics/freddy/freddy_musicbox.ogg")
            timer.Remove(timerID)
            if IsValid(ent.FL_ENT) then ent.FL_ENT:Input("TurnOff") end
            if IsValid(ent.DL_ENT) then ent.DL_ENT:Input("TurnOff") end
            
            timer.Simple(10, function()
                if IsValid(ent) and JOC.FailStateTriggered then
                    if IsValid(ent.FL_ENT) then ent.FL_ENT:SetKeyValue("brightness", "1") ent.FL_ENT:Input("TurnOn") end
                    if IsValid(ent.DL_ENT) then ent.DL_ENT:SetKeyValue("brightness", "0.5") ent.DL_ENT:Input("TurnOn") end
                    
                    print("[JOC] !!! BLACKOUT ENDED: FREDDY IS CHASING !!!")
                    UnlockAI(ent)
                end
            end)
        end
    end)
end

-- Collision Hook for FatProof Prop
hook.Add("ShouldCollide", "JOC_Freddy_FatProof", function(ent1, ent2)
    local freddy = nil
    local prop = nil
    
    if ent1:GetClass() == JOC.AI.Freddy.Class then freddy = ent1 prop = ent2
    elseif ent2:GetClass() == JOC.AI.Freddy.Class then freddy = ent2 prop = ent1 end
    
    if IsValid(freddy) and IsValid(prop) and prop:GetName() == "freddyfatproof" then
        return false -- Disable collision
    end
end)
