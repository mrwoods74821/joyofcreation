JOC = JOC or {}
JOC.Doors = JOC.Doors or {}

-- Configuration for individual doors if needed, or global defaults
JOC.Config.DoorAutoCloseDelay = 3
JOC.Config.DoorPlayerOpenSpeedMin = 90
JOC.Config.DoorPlayerOpenSpeedMax = 110
JOC.Config.DoorCloseSpeed = 400

-- Glide Door Configuration
JOC.GlideDoors = {
    ["lr_doorleft"] = { pos = Vector( 251.352432, -274.663422, 65.031250 ), ang = Angle( 3.993860, -0.936571, 0.000000 ) },
    ["lr_doorright"] = { pos = Vector( -14.395256, -276.749878, 65.031250 ), ang = Angle( 4.125860, 178.356232, 0.000000 ) },
    ["lr_doubledoor1"] = { pos = Vector( 123.303612, -258.933685, 65.031250 ), ang = Angle( 3.993860, -89.771912, 0.000000 ) },
    ["lr_doubledoor2"] = { pos = Vector( 123.303612, -258.933685, 65.031250 ), ang = Angle( 3.993860, -89.771912, 0.000000 ) },
}

local doorClasses = {
    ["func_door"] = true,
    ["func_door_rotating"] = true,
    ["prop_door_rotating"] = true
}

function JOC.Doors.GetDoorState(ent)
    if not IsValid(ent) then return 0, 0 end
    
    local state = 0
    local toggle = 0
    
    if ent.GetSaveValue then
        state = ent:GetSaveValue("m_eDoorState") or 0
        toggle = ent:GetSaveValue("m_toggle_state") or 0
    elseif ent.GetInternalVariable then
        state = ent:GetInternalVariable("m_eDoorState") or 0
        toggle = ent:GetInternalVariable("m_toggle_state") or 0
    end
    
    return state, toggle
end
function JOC.Doors.IsDoorFullyOpen(ent)
    if not IsValid(ent) then return false end
    local state, toggle = JOC.Doors.GetDoorState(ent)
    -- State 2: Open (BaseDoor), Toggle 0: Top (Rotating)
    return state == 2 or toggle == 0
end

function JOC.Doors.IsDoorFullyClosed(ent)
    if not IsValid(ent) then return true end -- Treat invalid/removed as "obstructed/invisible" for safety
    local state, toggle = JOC.Doors.GetDoorState(ent)
    -- State 0: Closed, Toggle 1: Bottom (Rotating)
    return state == 0 and toggle == 1
end

function JOC.Doors.GetDoorByName(name)
    if not name or name == "" then return nil end
    local entsFound = ents.FindByName(name)
    for _, e in ipairs(entsFound) do
        if doorClasses[e:GetClass()] then return e end
    end
    return nil
end

-- 1. Global Sound Suppression
hook.Add("EntityEmitSound", "JOC_DoorSoundSuppress", function(data)
    if not IsValid(data.Entity) then return end
    
    local class = data.Entity:GetClass()
    if doorClasses[class] then
        local sound = data.OriginalSoundName:lower()
        
        -- Allow our custom sounds, block everything else
        if sound:find("tjoc") or sound:find("door") and sound:find("close") then
            return true
        end
        
        return false
    end
end)

-- 2. No Collision with Doors
hook.Add("ShouldCollide", "JOC_DoorNoCollision", function(ent1, ent2)
    if not IsValid(ent1) or not IsValid(ent2) then return end
    
    -- Player check
    local ply, door
    if ent1:IsPlayer() then ply, door = ent1, ent2
    elseif ent2:IsPlayer() then ply, door = ent2, ent1 end
    
    if ply and door and doorClasses[door:GetClass()] then
        return false
    end

    -- NPC check (Ignited animatronics)
    local npc, npcDoor
    if string.find(ent1:GetClass(), "npc_drg_ignited_") then npc, npcDoor = ent1, ent2
    elseif string.find(ent2:GetClass(), "npc_drg_ignited_") then npc, npcDoor = ent2, ent1 end

    if npc and npcDoor and doorClasses[npcDoor:GetClass()] then
        return false
    end
end)

if SERVER then
    util.AddNetworkString("JOC_FlashlightFlash")

    hook.Add("PlayerUse", "JOC_DoorInteraction", function(ply, ent)
        if not IsValid(ent) or not doorClasses[ent:GetClass()] then return end
        
        -- FAIL STATE: No interaction allowed
        if JOC.FailStateTriggered then return false end

        -- Prevent interaction if door is already in any active state or locked
        local doorState, _ = JOC.Doors.GetDoorState(ent)

        -- State 1: Opening, 2: Open, 3: Closing
        if doorState ~= 0 or ent.JOC_InteractionLock then return false end
        
        -- Occupancy Check (Seat Preservation)
        -- If ANY player is currently gliding towards this door (or its siblings), reject interaction
        for _, p in ipairs(player.GetAll()) do
            if p:GetNWBool("JOC_IsGliding") then
                local glideDoor = p:GetNWEntity("JOC_GlideDoorEnt")
                if IsValid(glideDoor) and glideDoor == ent then
                    return false -- Occupied by 'p'
                end
                
                -- Also check siblings if needed, but usually siblings share the same primary interaction ent reference logic
                -- For now, simple direct check is sufficient since we set GlideDoorEnt on the clicked door
            end
        end
        
        -- Debounce to prevent doubling
        local now = CurTime()
        if (ent.JOC_LastUse or 0) > now - 0.5 then return false end
        ent.JOC_LastUse = now
        
        -- 1. Find siblings (Double Doors) FIRST
        local siblings = {ent}
        local name = ent:GetName()
        if name and name ~= "" then
            local prefix = name:match("^(.-)%d*$")
            if prefix and prefix ~= "" then
                for class, _ in pairs(doorClasses) do
                    for _, v in ipairs(ents.FindByClass(class)) do
                        if v ~= ent then
                            local vName = v:GetName()
                            if vName and string.StartWith(vName, prefix) then
                                table.insert(siblings, v)
                                v.JOC_LastUse = now
                            end
                        end
                    end
                end
            else
                for _, v in ipairs(ents.FindByName(name)) do
                    if v ~= ent and doorClasses[v:GetClass()] then
                        table.insert(siblings, v)
                        v.JOC_LastUse = now
                    end
                end
            end
        end

        -- 2. Animatronic Death Check (Check ALL siblings)
        local atBonnie = false
        local atFoxy = false
        for _, door in ipairs(siblings) do
            if JOC.AI.Bonnie.IsAtDoor(door) then atBonnie = true end
            if JOC.AI.Foxy.IsAtDoor(door) then atFoxy = true end
        end

        if atBonnie then
            JOC.AI.Bonnie.TriggerChase(ply)
        end
        if atFoxy then
            JOC.AI.Foxy.TriggerChase(ply)
        end
        
        if atBonnie or atFoxy then
            
            -- Keep ALL siblings permanently open
            for _, door in ipairs(siblings) do
                door.JOC_ForcedOpen = true
                print("[JOC] Door " .. (door:GetName() or "unnamed") .. " is now FORCED OPEN.")
            end
        end

        -- Play Interaction Gesture
        local seq = ply:LookupSequence("gesture_item_place_original")
        if seq and seq ~= -1 then
            ply:AnimRestartGesture(GESTURE_SLOT_CUSTOM, seq, true)
        end
        
        local glideData = JOC.GlideDoors[name]

        -- Handle Gliding
        if glideData and not (atBonnie or atFoxy) then
            -- Snap target pos to ground to prevent floating
            local floorTr = util.TraceLine({
                start = glideData.pos + Vector(0, 0, 50), -- Start higher for better trace
                endpos = glideData.pos - Vector(0, 0, 200),
                mask = MASK_SOLID_BRUSHONLY
            })
            
            local finalPos = floorTr.Hit and floorTr.HitPos or glideData.pos

            ply:SetNWBool("JOC_IsUsingDoor", true) -- Movement Lock
            ply:SetNWBool("JOC_IsGliding", true)
            ply:SetNWVector("JOC_GlidePos", finalPos)
            ply:SetNWVector("JOC_GlideAng", Vector(glideData.ang.p, glideData.ang.y, glideData.ang.r))
            ply:SetNWEntity("JOC_GlideDoorEnt", ent) -- Mark this door as occupied by this player
            
            -- SetMoveType(MOVETYPE_NONE) can sometimes prevent SetPos from working correctly in client/server prediction
            -- We'll use MOVETYPE_NOCLIP for players to ensure they can be glided through any stubborn geometry
            ply:SetMoveType(MOVETYPE_NOCLIP)
            
            -- Fallback unfreeze (Safety)
            local plyIndex = ply:EntIndex()
            timer.Create("JOC_GlideSafety_" .. plyIndex, 5, 1, function()
                if IsValid(ply) and ply:GetNWBool("JOC_IsGliding") then
                    ply:SetNWBool("JOC_IsGliding", false)
                    ply:SetNWEntity("JOC_GlideDoorEnt", NULL)
                    ply:SetMoveType(MOVETYPE_WALK)
                end
            end)

            -- Wait for door to open fully
            local entIndex = ent:EntIndex()
            timer.Create("JOC_GlideCheck_" .. entIndex, 0.1, 0, function()
                if not IsValid(ent) or not IsValid(ply) then 
                    timer.Remove("JOC_GlideCheck_" .. entIndex)
                    return 
                end

                -- Try both SaveValue and InternalVariable, and multiple state fields
                local currentState, toggleState = JOC.Doors.GetDoorState(ent)
                
                -- State 2: Open (BaseDoor), Toggle 0: Top (Rotating)
                if currentState == 2 or toggleState == 0 then
                    timer.Remove("JOC_GlideCheck_" .. entIndex)
                    timer.Remove("JOC_GlideSafety_" .. plyIndex)
                    
                    print("[JOC] Door Open Detected (" .. (ent:GetName() or "no name") .. ") - Triggering Global Flash")

                    -- Trigger Flashlight Flash (GLOBAL SYNC) - SKIP IF BONNIE/FOXY PRESENT
                    if not (atBonnie or atFoxy) then
                        net.Start("JOC_FlashlightFlash")
                        net.WriteEntity(ent)
                        net.Broadcast()
                        
                        -- Server-side Physical Light (Multiplayer support)
                        if JOC.ToggleFlashlight then
                            JOC.ToggleFlashlight(ply, true)
                            timer.Simple(1, function()
                                if IsValid(ply) then JOC.ToggleFlashlight(ply, false) end
                            end)
                        end
                    end

                    -- Trigger Server-side Flash Hook for AI
                    hook.Run("JOC_Animatronic_Flashed", ent)


                    -- Release gliding view 1 second after flash
                    timer.Simple(1, function()
                        if IsValid(ply) then
                            ply:SetNWBool("JOC_IsGliding", false)
                            -- JOC_IsUsingDoor remains true until door closes
                            ply:SetMoveType(MOVETYPE_WALK)
                        end
                    end)
                end
            end)
        end

        -- Shared randomized Speed
        local randomSpeed = math.random(JOC.Config.DoorPlayerOpenSpeedMin, JOC.Config.DoorPlayerOpenSpeedMax)
        
        -- Apply to all siblings
        for _, door in ipairs(siblings) do
            door.JOC_InteractionLock = true -- Strict lock
            door:SetKeyValue("speed", randomSpeed)
            door:Fire("Open")
            
            -- Only emit sound on the door if it was actually closed (preventing sound spam on open doors)
            door:EmitSound("tjoc/doors/SFX_DoorOpen.ogg", 75, 100, 1)
            
            -- Auto-Close Timer for each sibling
            local timerID = "JOC_DoorAutoClose_" .. door:EntIndex()
            if timer.Exists(timerID) then timer.Remove(timerID) end
            
            timer.Create(timerID, JOC.Config.DoorAutoCloseDelay, 1, function()
                if IsValid(door) then
                    -- DON'T CLOSE if forced open by animatronic
                    if door.JOC_ForcedOpen then 
                        print("[JOC] Door " .. (door:GetName() or "unnamed") .. " auto-close blocked (Forced Open)")
                        return 
                    end
                    
                    door:SetKeyValue("speed", JOC.Config.DoorCloseSpeed)
                    door:Fire("Close")
                    door:EmitSound("tjoc/doors/door close.ogg", 75, 100, 1)
                    
                    -- Release the lock and player movement after 0.5s (Faster slam)
                    timer.Simple(0.5, function()
                        if IsValid(door) then door.JOC_InteractionLock = nil end
                        
                        -- Find the player who was using this door and release them
                        for _, p in ipairs(player.GetAll()) do
                            if p:GetNWEntity("JOC_GlideDoorEnt") == door then
                                p:SetNWBool("JOC_IsUsingDoor", false)
                                p:SetNWEntity("JOC_GlideDoorEnt", NULL)
                            end
                        end
                    end)
                end
            end)
        end

        return false
    end)
    
    -- API: Check if a door type is currently being used (GLIDING or INTERACTION LOCK)
    function JOC.Doors.IsDoorBusy(doorType)
        -- doorType: "Left", "Right", "Center"
        local expectedName = nil
        if doorType == "Left" then expectedName = "lr_doorleft"
        elseif doorType == "Right" then expectedName = "lr_doorright"
        elseif doorType == "Center" then expectedName = "lr_doubledoor" end -- Prefix check
        
        for _, ply in ipairs(player.GetAll()) do
            if ply:GetNWBool("JOC_IsUsingDoor") then
                local ent = ply:GetNWEntity("JOC_GlideDoorEnt")
                if IsValid(ent) then
                    local name = ent:GetName()
                    if doorType == "Center" then
                        if name:find("doubledoor") then return true end
                    elseif name == expectedName then
                        return true
                    end
                end
            end
        end
        return false
    end

    -- Server-side Glide Think (Correction for desync)
    hook.Add("Think", "JOC_GlideThink_SV", function()
        for _, ply in ipairs(player.GetAll()) do
            if ply:GetNWBool("JOC_IsUsingDoor") then
                local targetPos = ply:GetNWVector("JOC_GlidePos")
                
                if ply:GetNWBool("JOC_IsGliding") then
                    ply:SetPos(LerpVector(FrameTime() * 8, ply:GetPos(), targetPos))
                else
                    ply:SetPos(targetPos)
                end
            end
        end
    end)

    -- Ensure doors have no default sounds set in their keyvalues on spawn
    hook.Add("OnEntityCreated", "JOC_DoorInitialize", function(ent)
        timer.Simple(0, function()
            if IsValid(ent) and doorClasses[ent:GetClass()] then
                ent:SetKeyValue("noise1", "") -- Stop sound
                ent:SetKeyValue("noise2", "") -- Stop sound
                ent:SetKeyValue("closesound", "")
                ent:SetKeyValue("opensound", "")

                -- Force One-Way opening (Forward only)
                -- 1 is typically 'Open Forward Only' for most GMod door entities
                ent:SetKeyValue("opendir", "1")
                
                -- CRITICAL: Enable custom collision check so ShouldCollide hook works for NPCs
                ent:SetCustomCollisionCheck(true)
            end
        end)
    end)
    -- Helper: Get Side Name from Door (For AI Sync)
    function JOC.Doors.GetDoorSide(doorEnt)
        if not IsValid(doorEnt) then return nil end
        local name = doorEnt:GetName()
        if not name or name == "" then return nil end
        
        if string.find(name, "doorleft") then return "Left" end
        if string.find(name, "doorright") then return "Right" end
        if string.find(name, "doubledoor") then return "Center" end
        return nil
    end

    -- Force Open Logic (Called by AI)
    function JOC.Doors.ForceOpen(doorEnt)
        if not IsValid(doorEnt) then return end
        
        -- Cancel auto-close timer first
        local timerID = "JOC_DoorAutoClose_" .. doorEnt:EntIndex()
        if timer.Exists(timerID) then timer.Remove(timerID) end
        
        -- Find siblings (Double Doors)
        local siblings = {doorEnt}
        local name = doorEnt:GetName()
        if name and name ~= "" then
            local prefix = name:match("^(.-)%d*$")
            if prefix and prefix ~= "" then
                for class, _ in pairs(doorClasses) do
                    for _, v in ipairs(ents.FindByClass(class)) do
                        if v ~= doorEnt then
                            local vName = v:GetName()
                            if vName and string.StartWith(vName, prefix) then
                                table.insert(siblings, v)
                            end
                        end
                    end
                end
            else
                for _, v in ipairs(ents.FindByName(name)) do
                    if v ~= doorEnt and doorClasses[v:GetClass()] then
                        table.insert(siblings, v)
                    end
                end
            end
        end

        -- Open and Lock all
        for _, door in ipairs(siblings) do
            door.JOC_ForcedOpen = true
            door:Fire("Open")
            door.JOC_InteractionLock = true
            door:EmitSound("tjoc/doors/SFX_DoorOpen.ogg", 75, 100, 1)
            
            -- Cancel any existing timers on siblings too
            local sTimerID = "JOC_DoorAutoClose_" .. door:EntIndex()
            if timer.Exists(sTimerID) then timer.Remove(sTimerID) end
        end
        
        print("[JOC] Doors " .. (name or "unnamed") .. " FORCED OPEN by AI.")
    end

    -- Force Close Logic (Called by AI)
    function JOC.Doors.ForceClose(doorEnt)
        if not IsValid(doorEnt) then return end
        
        -- Cancel auto-close timer first
        local timerID = "JOC_DoorAutoClose_" .. doorEnt:EntIndex()
        if timer.Exists(timerID) then timer.Remove(timerID) end
        
        -- Find siblings (Double Doors)
        local siblings = {doorEnt}
        local name = doorEnt:GetName()
        if name and name ~= "" then
            local prefix = name:match("^(.-)%d*$")
            if prefix and prefix ~= "" then
                for class, _ in pairs(doorClasses) do
                    for _, v in ipairs(ents.FindByClass(class)) do
                        if v ~= doorEnt then
                            local vName = v:GetName()
                            if vName and string.StartWith(vName, prefix) then
                                table.insert(siblings, v)
                            end
                        end
                    end
                end
            else
                for _, v in ipairs(ents.FindByName(name)) do
                    if v ~= doorEnt and doorClasses[v:GetClass()] then
                        table.insert(siblings, v)
                    end
                end
            end
        end

        -- Slam all
        for _, door in ipairs(siblings) do
             door:SetKeyValue("speed", 300) -- Fast
             door:Fire("Close")
             door:EmitSound("tjoc/doors/DoorSlam1.ogg", 85, 100, 1)
             
             -- Apply interaction lock
             door.JOC_InteractionLock = true
             local sTimerID = "JOC_DoorAutoClose_" .. door:EntIndex()
             if timer.Exists(sTimerID) then timer.Remove(sTimerID) end
        end
        
        -- Unlock after a short delay (Freddy Slam)
        timer.Simple(1, function()
            for _, door in ipairs(siblings) do
                if IsValid(door) then door.JOC_InteractionLock = nil end
            end

            -- Find the player who was using this door and release them
            for _, p in ipairs(player.GetAll()) do
                local glideDoor = p:GetNWEntity("JOC_GlideDoorEnt")
                if IsValid(glideDoor) then
                    for _, door in ipairs(siblings) do
                        if glideDoor == door then
                            p:SetNWBool("JOC_IsUsingDoor", false)
                            p:SetNWBool("JOC_IsGliding", false)
                            p:SetNWEntity("JOC_GlideDoorEnt", NULL)
                            p:SetMoveType(MOVETYPE_WALK)
                            break
                        end
                    end
                end
            end
        end)
    end
end

if CLIENT then
    net.Receive("JOC_FlashlightFlash", function()
        local door = net.ReadEntity() -- unused for now visually, but available
        if JOC.ToggleFlashlight then
            JOC.ToggleFlashlight(true)
            timer.Simple(1, function()
                JOC.ToggleFlashlight(false)
            end)
        end
    end)

    hook.Add("CalcView", "JOC_GlideView", function(ply, pos, ang, fov)
        if ply:GetNWBool("JOC_IsUsingDoor") then
            local targetPos = ply:GetNWVector("JOC_GlidePos")
            local targetVecAng = ply:GetNWVector("JOC_GlideAng")
            local targetAng = Angle(targetVecAng.x, targetVecAng.y, targetVecAng.z)
            
            local view = {}
            local eyeOffset = ply:GetViewOffset() or Vector(0, 0, 64)
            
            if ply:GetNWBool("JOC_IsGliding") then
                -- Smoothly interpolate during the glide approach
                view.origin = LerpVector(FrameTime() * 10, pos, targetPos + eyeOffset)
                view.angles = LerpAngle(FrameTime() * 10, ang, targetAng)
            else
                -- Lock view to the target once glide is finished
                view.origin = targetPos + eyeOffset
                view.angles = targetAng
            end
            
            return view
        end
    end)

    hook.Add("StartCommand", "JOC_DoorLockInput", function(ply, cmd)
        if not IsValid(ply) or not ply:GetNWBool("JOC_IsUsingDoor") then return end

        -- Clear ALL movement buttons
        cmd:ClearButtons()
        cmd:ClearMovement()
        
        -- Lock View Angles
        local targetVecAng = ply:GetNWVector("JOC_GlideAng")
        local targetAng = Angle(targetVecAng.x, targetVecAng.y, targetVecAng.z)
        
        if ply:GetNWBool("JOC_IsGliding") then
             -- During glide, we let the CalcView handle the visual smoothing, but we force the command angles
             -- to the target to prevent "fighting" the mouse
             cmd:SetViewAngles(targetAng)
        else
             -- Once locked, strictly enforce the angle
             cmd:SetViewAngles(targetAng)
        end
    end)
end

    -- Cancel Auto-Close Logic (Used by Freddy Flash)
    function JOC.Doors.CancelAutoClose(doorEnt)
        if not IsValid(doorEnt) then return end
        
        -- Cancel main timer
        local timerID = "JOC_DoorAutoClose_" .. doorEnt:EntIndex()
        if timer.Exists(timerID) then timer.Remove(timerID) end
        
        -- Cancel sibling timers
        local name = doorEnt:GetName()
        if name and name ~= "" then
             local prefix = name:match("^(.-)%d*$")
             if prefix and prefix ~= "" then
                -- Final all doors with this prefix
                for class, _ in pairs(doorClasses) do
                    for _, v in ipairs(ents.FindByClass(class)) do
                        if v ~= doorEnt then
                            local vName = v:GetName()
                            if vName and string.StartWith(vName, prefix) then
                                local sTimerID = "JOC_DoorAutoClose_" .. v:EntIndex()
                                if timer.Exists(sTimerID) then timer.Remove(sTimerID) end
                            end
                        end
                    end
                end
             else
                -- Fallback to exact match
                for _, v in ipairs(ents.FindByName(name)) do
                    if v ~= doorEnt and doorClasses[v:GetClass()] then
                        local sTimerID = "JOC_DoorAutoClose_" .. v:EntIndex()
                        if timer.Exists(sTimerID) then timer.Remove(sTimerID) end
                    end
                end
             end
        end
    end

-- Fail State: Force Open Center Doors (Slow Creak)
function JOC.Doors.TriggerFailState()
    if not SERVER then return end
    
    local centerDoors = {"lr_doubledoor1", "lr_doubledoor2"}
    
    -- 1. WAIT 5 SECONDS before anything happens
    timer.Simple(5, function()
        for _, name in ipairs(centerDoors) do
            local entsFound = ents.FindByName(name)
            for _, door in ipairs(entsFound) do
                if IsValid(door) then
                    -- 2. Slow down speed (approx 13-15 speed = ~7s for 90 deg)
                    door:SetKeyValue("speed", "13") 
                    
                    -- 3. Play Creak Sound (Localized at door, SNDLVL 85dB)
                    door:EmitSound("tjoc/doors/SFX_Office_DoorCreak.ogg", 85, 100, 1, CHAN_AUTO)
                    
                    -- 4. Force Open
                    door:Fire("Open")
                    door.JOC_InteractionLock = true
                end
            end
        end
    end)
end
-- Game Lifecycle Management
hook.Add("JOC_GameStart", "JOC_Doors_Reset", function()
    print("[JOC] Resetting all doors for New Game...")
    for class, _ in pairs(doorClasses) do
        for _, ent in ipairs(ents.FindByClass(class)) do
            if IsValid(ent) then
                ent.JOC_ForcedOpen = nil
                ent.JOC_InteractionLock = nil
            end
        end
    end
end)

hook.Add("JOC_GameStop", "JOC_Doors_StopReset", function()
    -- Also reset on stop to be safe
    for class, _ in pairs(doorClasses) do
        for _, ent in ipairs(ents.FindByClass(class)) do
            if IsValid(ent) then
                ent.JOC_ForcedOpen = nil
                ent.JOC_InteractionLock = nil
            end
        end
    end
end)
