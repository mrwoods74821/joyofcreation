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
        mask = MASK_SOLID_BRUSHONLY
    })
    return tr.Hit and tr.HitPos or pos
end

-- Helper: Lockdown AI
local function LockdownAI(ent)
    if not IsValid(ent) then return end
    ent.DRG_NoAI = true 
    ent.NoAI = true
    ent.BehaveUpdate = function() end
    ent.RunBehaviour = function() end
    ent:SetMoveType( MOVETYPE_NONE )
    ent:SetNotSolid( true )
    ent:SetCollisionGroup( COLLISION_GROUP_DEBRIS ) 
    ent:DrawShadow( false )
    if ent.StopMoving then ent:StopMoving() end
    ent:DropToFloor()
    
    ent.Think = function(s)
        local seq = s:GetSequence()
        local name = s:GetSequenceName(seq)
        
        -- Don't loop lightscare
        if name == "lightscare" then
            if s:GetCycle() >= 0.98 then
                s:SetCycle(0.98)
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

        if occupant then
             print("[JOC] Skipping Foxy spawn at " .. s .. " - " .. occupant .. " is there.")
        elseif doorBusy then
             print("[JOC] Skipping Foxy spawn at " .. s .. " - Door is busy.")
        else
            table.insert(validSpots, s)
        end
    end
    
    if #validSpots == 0 then validSpots = allSpots end
    local chosen = validSpots[math.random(1, #validSpots)]
    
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
            if IsValid(npcEnt) and not isLeaving then
                JOC.AI.Foxy.Despawn(true)
            end
        end)
    end
end

-- Logic: Despawn Foxy
function JOC.AI.Foxy.Despawn(scheduleNext)
    print("[JOC] Foxy Despawning. ScheduleNext: " .. tostring(scheduleNext))
    
    if IsValid(npcEnt) then 
        timer.Remove("JOC_Glitch_" .. npcEnt:EntIndex())
        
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
    isLeaving = false
    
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
    return doorEnt:GetPos():DistToSqr(npcEnt:GetPos()) < 250 * 250
end

-- API: Get Current Room
function JOC.AI.Foxy.GetCurrentRoom()
    return currentPathName
end

-- Lifecycle
function JOC.AI.Foxy.Start()
    -- Only activate if Freddy has been flashed 6+ times
    if JOC.Flashes < 6 then
        print("[JOC] Foxy AI remains inactive (Flashes < 6)")
        active = false
        return 
    end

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

hook.Add("JOC_GameStart", "JOC_AI_Foxy_Start", function() JOC.AI.Foxy.Start() end)
hook.Add("JOC_GameStop", "JOC_AI_Foxy_Stop", function() JOC.AI.Foxy.Stop() end)

-- Interaction: Stared at for 3s
net.Receive("JOC_Foxy_LookedAt", function(len, ply)
    if not active or not IsValid(npcEnt) or isLeaving then return end
    
    isLeaving = true
    timer.Remove("JOC_Foxy_Despawn")
    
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

    -- 1. Play Lightscare Animation
    local seq = npcEnt:LookupSequence("lightscare")
    if seq and seq ~= -1 then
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
