-- Bonnie Analysis & Logic
JOC = JOC or {}
JOC.AI = JOC.AI or {}
JOC.AI.Bonnie = {}

JOC.AI.Bonnie.Class = "npc_drg_ignited_bonnie"

-- Positions (Single position per camera)
JOC.AI.Bonnie.Positions = {
    ["Right"] = { pos = Vector(-151.905533, -292.697479, 65.031250), ang = Angle(0, 50, 0) },
    ["Center"] = { pos = Vector(117.810463, -399.656158, 64.031250), ang = Angle(0, 130, 0) },
    ["Left"] = { pos = Vector(395.108307, -271.772583, 64.031250), ang = Angle(0, 150, 0) }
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
        mask = MASK_SOLID_BRUSHONLY
    })
    return tr.Hit and tr.HitPos or pos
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

-- Helper: Lockdown AI
local function LockdownAI(ent)
    if not IsValid(ent) then return end
    ent.DRG_NoAI = true 
    ent.NoAI = true
    -- ent.Think = function() end -- REMOVED: Think is needed for FrameAdvance
    ent.BehaveUpdate = function() end
    ent.RunBehaviour = function() end
    ent:SetMoveType( MOVETYPE_NONE )
    ent:SetNotSolid( true )
    ent:SetCollisionGroup( COLLISION_GROUP_DEBRIS ) 
    ent:DrawShadow( false )
    if ent.StopMoving then ent:StopMoving() end
    ent:DropToFloor()
    
    -- Force animation updates even without AI
    ent.Think = function(s)
        -- If we are in the jumpscare sequence, don't let it loop
        local seq = s:GetSequence()
        local name = s:GetSequenceName(seq)
        
        if name == "jumpscare" then
            if s:GetCycle() >= 0.98 then
                s:SetCycle(0.98) -- Freeze at end
                return true
            end
        end
        
        s:FrameAdvance()
        s:NextThink(CurTime())
        return true
    end
end

-- Helper: Anim Glitch Timer
local function StartGlitchTimer(ent)
    if not IsValid(ent) or not active then return end
    
    local timerID = "JOC_Glitch_" .. ent:EntIndex()
    local nextGlitch = math.random(30, 180)
    
    timer.Create(timerID, nextGlitch, 1, function()
        if not IsValid(ent) or not active then return end
        
        local snd = math.random(1, 2) == 1 and "tjoc/sfx_animglitch.ogg" or "tjoc/sfx_animglitchshort.ogg"
        ent:EmitSound(snd, 75, 100, 0.8, CHAN_AUTO, 0, 31) -- Muffled DSP 31
        
        StartGlitchTimer(ent) -- Loop
    end)
end

-- Logic: Spawn Bonnie (Activate)
function JOC.AI.Bonnie.Spawn()
    if not active then return end -- Should only spawn if game is active
    
    -- Pick Random Spot (Filter out Freddy's Current Stage 3 Location)
    local allSpots = {"Right", "Center", "Left"}
    local validSpots = {}
    
    for _, s in ipairs(allSpots) do
        local camID = JOC.AI.Bonnie.CameraMap[s]
        
        -- CRITICAL: Unified Room Occupancy Check
        local occupant = JOC.AI.GetRoomOccupant and JOC.AI.GetRoomOccupant(s)
        local doorBusy = (JOC.Doors and JOC.Doors.IsDoorBusy and JOC.Doors.IsDoorBusy(s))
        
        if occupant then
            print("[JOC] Skipping Bonnie spawn at " .. s .. " because " .. occupant .. " is there.")
        elseif doorBusy then
            print("[JOC] Skipping Bonnie spawn at " .. s .. " because door is BUSY.")
        else
            table.insert(validSpots, s)
        end
    end
    
    -- Fallback to all spots if somehow none are valid (though unlikely)
    if #validSpots == 0 then validSpots = allSpots end
    
    local chosen = validSpots[math.random(1, #validSpots)]
    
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

        -- Randomize Idle Animation
        local idles = {"idle", "idle2"}
        local chosenSeq = table.Random(idles)
        local seqID = npcEnt:LookupSequence(chosenSeq)
        if seqID and seqID ~= -1 then
            npcEnt:ResetSequence(seqID)
            npcEnt:SetCycle(0)
        end
        
        -- Start Periodic Glitch Sounds
        StartGlitchTimer(npcEnt)
        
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
    print("[JOC] Bonnie Despawning from " .. path .. " (ScheduleNext: " .. tostring(scheduleNext) .. ")")
    
    if IsValid(npcEnt) then
        timer.Remove("JOC_Glitch_" .. npcEnt:EntIndex())
        -- Play departure sound at his last position
        JOC.AI.Bonnie.PlaySound(npcEnt:GetPos())
        npcEnt:Remove()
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
    
    if scheduleNext and active then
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
    
    -- Distance check is safest
    if doorEnt:GetPos():DistToSqr(npcEnt:GetPos()) < 250 * 250 then
        return true
    end
    return false
end

-- API: Get Current Room (For Freddy Collision)
function JOC.AI.Bonnie.GetCurrentRoom()
    return currentPathName
end

-- Game Lifecycle
function JOC.AI.Bonnie.Start()
    -- Only activate if Freddy has been flashed 3+ times
    if JOC.Flashes < 3 then 
        print("[JOC] Bonnie AI remains inactive (Flashes < 3)")
        active = false
        return 
    end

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

-- Hooks
hook.Add("JOC_GameStart", "JOC_AI_Bonnie_Start", function() JOC.AI.Bonnie.Start() end)
hook.Add("JOC_GameStop", "JOC_AI_Bonnie_Stop", function() JOC.AI.Bonnie.Stop() end)

-- Net Handler: Player Looked At Bonnie
net.Receive("JOC_Bonnie_LookedAt", function(len, ply)
    if not active or not IsValid(npcEnt) or isAttacking then 
        return 
    end
    
    isAttacking = true
    
    -- Stop the auto-despawn timer so it doesn't kill Bonnie during the animation
    timer.Remove("JOC_Bonnie_Despawn")
    
    -- 1. Trigger Attack Animation / "Jumpscare"
    -- Get duration to match camera break exactly
    local seqID = npcEnt:LookupSequence("jumpscare")
    local duration = 2.0 -- Default fallback
    
    if seqID and seqID ~= -1 then
        npcEnt:ResetSequence(seqID)
        npcEnt:SetCycle(0)
        npcEnt:SetPlaybackRate(1.0)
        duration = npcEnt:SequenceDuration(seqID)
    end
    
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
    end)
end)

