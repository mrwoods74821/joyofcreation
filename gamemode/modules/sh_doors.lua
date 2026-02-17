JOC = JOC or {}
JOC.Doors = JOC.Doors or {}

-- Configuration for individual doors if needed, or global defaults
JOC.Config.DoorAutoCloseDelay = 3
JOC.Config.DoorPlayerOpenSpeedMin = 90
JOC.Config.DoorPlayerOpenSpeedMax = 110
JOC.Config.DoorCloseSpeed = 400

-- Glide Door Configuration
JOC.GlideDoors = {
    ["lr_doorleft"] = { pos = Vector(251.352432, -274.663422, 65.031250), ang = Angle(3.993860, -0.936571, 0.000000) },
    ["lr_doorright"] = { pos = Vector(-14.395256, -276.749878, 65.031250), ang = Angle(4.125860, 178.356232, 0.000000) },
    ["lr_doubledoor1"] = { pos = Vector(123.303612, -258.933685, 65.031250), ang = Angle(3.993860, -89.771912, 0.000000) },
    ["lr_doubledoor2"] = { pos = Vector(123.303612, -258.933685, 65.031250), ang = Angle(3.993860, -89.771912, 0.000000) },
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

-- Strictly closed = not open, not opening, not closing (must be in closed resting state)
function JOC.Doors.IsDoorStrictlyClosed(ent)
    if not IsValid(ent) then return false end
    local state, toggle = JOC.Doors.GetDoorState(ent)
    return state == 0 and toggle == 1
end

-- Side-level strict check (center requires both siblings closed)
function JOC.Doors.IsDoorSideStrictlyClosed(side)
    if side == "Left" then
        local door = JOC.Doors.GetDoorByName("lr_doorleft")
        return IsValid(door) and JOC.Doors.IsDoorStrictlyClosed(door)
    elseif side == "Right" then
        local door = JOC.Doors.GetDoorByName("lr_doorright")
        return IsValid(door) and JOC.Doors.IsDoorStrictlyClosed(door)
    elseif side == "Center" then
        local d1 = JOC.Doors.GetDoorByName("lr_doubledoor1")
        local d2 = JOC.Doors.GetDoorByName("lr_doubledoor2")
        return IsValid(d1) and IsValid(d2) and JOC.Doors.IsDoorStrictlyClosed(d1) and JOC.Doors.IsDoorStrictlyClosed(d2)
    end
    return false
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

    local DoorGroupLocks = DoorGroupLocks or {}

    local function SanitizeTimerKey(key)
        return string.gsub(tostring(key or "door"), "[^%w_]", "_")
    end

    local function GetDoorGroupKey(ent)
        if not IsValid(ent) then return "invalid" end
        local name = ent:GetName() or ""
        if name == "" then
            return "ent_" .. ent:EntIndex()
        end
        if string.find(name, "doubledoor") then
            return "lr_doubledoor"
        end
        local prefix = name:match("^(.-)%d*$")
        if prefix and prefix ~= "" then
            return prefix
        end
        return name
    end

    local function GetDoorSiblings(ent)
        if not IsValid(ent) then return {} end

        local siblings = { ent }
        local name = ent:GetName()
        if not name or name == "" then
            return siblings
        end

        local prefix = name:match("^(.-)%d*$")
        if prefix and prefix ~= "" then
            for class, _ in pairs(doorClasses) do
                for _, v in ipairs(ents.FindByClass(class)) do
                    if v ~= ent then
                        local vName = v:GetName()
                        if vName and string.StartWith(vName, prefix) then
                            table.insert(siblings, v)
                        end
                    end
                end
            end
        else
            for _, v in ipairs(ents.FindByName(name)) do
                if v ~= ent and doorClasses[v:GetClass()] then
                    table.insert(siblings, v)
                end
            end
        end

        return siblings
    end

    local function RemoveGroupTimers(groupKey)
        local tk = SanitizeTimerKey(groupKey)
        timer.Remove("JOC_DoorAutoClose_" .. tk)
        timer.Remove("JOC_DoorUnlock_" .. tk)
    end

    local function ReleaseDoorPlayer(ply)
        if not IsValid(ply) then return end
        ply:SetNWBool("JOC_IsUsingDoor", false)
        ply:SetNWBool("JOC_IsGliding", false)
        ply:SetNWEntity("JOC_GlideDoorEnt", NULL)
        ply:SetNWString("JOC_GlideDoorGroup", "")
        ply:SetMoveType(MOVETYPE_WALK)
    end

    local function SetGroupLock(groupKey, owner, siblings)
        DoorGroupLocks[groupKey] = DoorGroupLocks[groupKey] or {}
        DoorGroupLocks[groupKey].owner = owner
        DoorGroupLocks[groupKey].siblings = siblings or DoorGroupLocks[groupKey].siblings or {}
    end

    local function GetGroupLock(groupKey)
        DoorGroupLocks[groupKey] = DoorGroupLocks[groupKey] or {}
        return DoorGroupLocks[groupKey]
    end

    local function IsGroupLockedByOther(groupKey, ply)
        local lock = GetGroupLock(groupKey)
        return IsValid(lock.owner) and lock.owner ~= ply
    end

    local function ClearGroupLock(groupKey)
        local lock = GetGroupLock(groupKey)
        lock.owner = nil
        lock.siblings = lock.siblings or {}
    end

    local function UnlockGroupDoors(siblings)
        for _, door in ipairs(siblings or {}) do
            if IsValid(door) then
                door.JOC_InteractionLock = nil
            end
        end
    end

    hook.Add("PlayerUse", "JOC_DoorInteraction", function(ply, ent)
        if not IsValid(ent) or not doorClasses[ent:GetClass()] then return end

        -- FAIL STATE: No interaction allowed
        if JOC.FailStateTriggered then return false end

        local groupKey = GetDoorGroupKey(ent)
        local siblings = GetDoorSiblings(ent)
        local lock = GetGroupLock(groupKey)

        -- Block if another player currently owns this door group
        if IsGroupLockedByOther(groupKey, ply) then return false end

        -- Block if ANY sibling is currently opening/open/closing or locked
        for _, door in ipairs(siblings) do
            local doorState = JOC.Doors.GetDoorState(door)
            if doorState ~= 0 or door.JOC_InteractionLock then
                return false
            end
        end

        -- Debounce to prevent doubling
        local now = CurTime()
        for _, door in ipairs(siblings) do
            if (door.JOC_LastUse or 0) > now - 0.5 then return false end
        end
        for _, door in ipairs(siblings) do
            door.JOC_LastUse = now
        end

        -- Block interaction while Bonnie/Foxy are actively in break/retreat/attack animation windows
        for _, door in ipairs(siblings) do
            if JOC.AI.Bonnie and JOC.AI.Bonnie.IsBusyAtDoor and JOC.AI.Bonnie.IsBusyAtDoor(door) then
                return false
            end
            if JOC.AI.Foxy and JOC.AI.Foxy.IsBusyAtDoor and JOC.AI.Foxy.IsBusyAtDoor(door) then
                return false
            end
        end

        -- Animatronic death check (existing behavior preserved)
        local atBonnie = false
        local atFoxy = false
        for _, door in ipairs(siblings) do
            if JOC.AI.Bonnie and JOC.AI.Bonnie.IsAtDoor and JOC.AI.Bonnie.IsAtDoor(door) then atBonnie = true end
            if JOC.AI.Foxy and JOC.AI.Foxy.IsAtDoor and JOC.AI.Foxy.IsAtDoor(door) then atFoxy = true end
        end

        if atBonnie and JOC.AI.Bonnie and JOC.AI.Bonnie.TriggerChase then
            JOC.AI.Bonnie.TriggerChase(ply)
        end
        if atFoxy and JOC.AI.Foxy and JOC.AI.Foxy.TriggerChase then
            JOC.AI.Foxy.TriggerChase(ply)
        end

        if atBonnie or atFoxy then
            for _, door in ipairs(siblings) do
                door.JOC_ForcedOpen = true
                print("[JOC] Door " .. (door:GetName() or "unnamed") .. " is now FORCED OPEN.")
            end
        end

        -- Take ownership for this interaction cycle
        SetGroupLock(groupKey, ply, siblings)

        -- Play interaction gesture
        local seq = ply:LookupSequence("gesture_item_place_original")
        if seq and seq ~= -1 then
            ply:AnimRestartGesture(GESTURE_SLOT_CUSTOM, seq, true)
        end

        local doorName = ent:GetName()
        local glideData = JOC.GlideDoors[doorName]

        -- Handle gliding
        if glideData and not (atBonnie or atFoxy) then
            local floorTr = util.TraceLine({
                start = glideData.pos + Vector(0, 0, 50),
                endpos = glideData.pos - Vector(0, 0, 200),
                mask = MASK_SOLID_BRUSHONLY
            })

            local finalPos = floorTr.Hit and floorTr.HitPos or glideData.pos

            ply:SetNWBool("JOC_IsUsingDoor", true)
            ply:SetNWBool("JOC_IsGliding", true)
            ply:SetNWVector("JOC_GlidePos", finalPos)
            ply:SetNWVector("JOC_GlideAng", Vector(glideData.ang.p, glideData.ang.y, glideData.ang.r))
            ply:SetNWEntity("JOC_GlideDoorEnt", ent)
            ply:SetNWString("JOC_GlideDoorGroup", groupKey)
            ply:SetMoveType(MOVETYPE_NOCLIP)

            local plyIndex = ply:EntIndex()
            local tk = SanitizeTimerKey(groupKey)
            timer.Create("JOC_GlideSafety_" .. tk .. "_" .. plyIndex, 5, 1, function()
                if not IsValid(ply) then return end
                if ply:GetNWBool("JOC_IsGliding") and ply:GetNWString("JOC_GlideDoorGroup", "") == groupKey then
                    ply:SetNWBool("JOC_IsGliding", false)
                    ply:SetMoveType(MOVETYPE_WALK)
                end
            end)

            -- Wait for door to open fully (owner-only check)
            timer.Create("JOC_GlideCheck_" .. tk .. "_" .. plyIndex, 0.1, 0, function()
                local currentLock = GetGroupLock(groupKey)
                if not IsValid(ent) or not IsValid(ply) then
                    timer.Remove("JOC_GlideCheck_" .. tk .. "_" .. plyIndex)
                    return
                end
                if currentLock.owner ~= ply then
                    timer.Remove("JOC_GlideCheck_" .. tk .. "_" .. plyIndex)
                    return
                end

                local currentState, toggleState = JOC.Doors.GetDoorState(ent)
                if currentState == 2 or toggleState == 0 then
                    timer.Remove("JOC_GlideCheck_" .. tk .. "_" .. plyIndex)
                    timer.Remove("JOC_GlideSafety_" .. tk .. "_" .. plyIndex)

                    print("[JOC] Door Open Detected (" .. (ent:GetName() or "no name") .. ") - Triggering Global Flash")

                    if not (atBonnie or atFoxy) then
                        net.Start("JOC_FlashlightFlash")
                        net.WriteEntity(ent)
                        net.Broadcast()

                        -- Keep existing behavior (owner physical light only)
                        if JOC.ToggleFlashlight then
                            JOC.ToggleFlashlight(ply, true)
                            timer.Simple(1, function()
                                if IsValid(ply) then JOC.ToggleFlashlight(ply, false) end
                            end)
                        end
                    end

                    hook.Run("JOC_Animatronic_Flashed", ent)

                    timer.Simple(1, function()
                        if IsValid(ply) and ply:GetNWString("JOC_GlideDoorGroup", "") == groupKey then
                            ply:SetNWBool("JOC_IsGliding", false)
                            ply:SetMoveType(MOVETYPE_WALK)
                        end
                    end)
                end
            end)
        end

        -- Shared randomized speed
        local randomSpeed = math.random(JOC.Config.DoorPlayerOpenSpeedMin, JOC.Config.DoorPlayerOpenSpeedMax)

        -- Apply to all siblings
        for _, door in ipairs(siblings) do
            door.JOC_InteractionLock = true
            door:SetKeyValue("speed", randomSpeed)
            door:Fire("Open")
            door:EmitSound("tjoc/doors/SFX_DoorOpen.ogg", 75, 100, 1)
        end

        -- One authoritative auto-close timer per group
        RemoveGroupTimers(groupKey)
        local tk = SanitizeTimerKey(groupKey)
        timer.Create("JOC_DoorAutoClose_" .. tk, JOC.Config.DoorAutoCloseDelay, 1, function()
            local currentLock = GetGroupLock(groupKey)
            local ownedSiblings = currentLock.siblings or siblings
            local owner = currentLock.owner

            if #ownedSiblings == 0 then
                ClearGroupLock(groupKey)
                return
            end

            local forcedOpen = false
            for _, door in ipairs(ownedSiblings) do
                if IsValid(door) and door.JOC_ForcedOpen then
                    forcedOpen = true
                    break
                end
            end

            if forcedOpen then
                print("[JOC] Door group " .. tostring(groupKey) .. " auto-close blocked (Forced Open)")
                return
            end

            for _, door in ipairs(ownedSiblings) do
                if IsValid(door) then
                    door:SetKeyValue("speed", JOC.Config.DoorCloseSpeed)
                    door:Fire("Close")
                    door:EmitSound("tjoc/doors/door close.ogg", 75, 100, 1)
                end
            end

            timer.Create("JOC_DoorUnlock_" .. tk, 0.5, 1, function()
                UnlockGroupDoors(ownedSiblings)
                if IsValid(owner) then
                    ReleaseDoorPlayer(owner)
                end
                ClearGroupLock(groupKey)
            end)
        end)

        return false
    end)

    -- API: Check if a door type is currently being used (group lock + interaction lock)
    function JOC.Doors.IsDoorBusy(doorType)
        local names = {}
        if doorType == "Left" then
            names = { "lr_doorleft" }
        elseif doorType == "Right" then
            names = { "lr_doorright" }
        elseif doorType == "Center" then
            names = { "lr_doubledoor1", "lr_doubledoor2" }
        end

        for _, name in ipairs(names) do
            local door = JOC.Doors.GetDoorByName(name)
            if IsValid(door) then
                local groupKey = GetDoorGroupKey(door)
                local lock = GetGroupLock(groupKey)
                if IsValid(lock.owner) then return true end

                local siblings = GetDoorSiblings(door)
                for _, sibling in ipairs(siblings) do
                    if IsValid(sibling) and sibling.JOC_InteractionLock then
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

    -- Cleanup owner lock if player disconnects
    hook.Add("PlayerDisconnected", "JOC_DoorOwnerCleanup_Disconnect", function(ply)
        for groupKey, lock in pairs(DoorGroupLocks) do
            if lock and lock.owner == ply then
                UnlockGroupDoors(lock.siblings or {})
                RemoveGroupTimers(groupKey)
                ClearGroupLock(groupKey)
            end
        end
    end)

    -- Cleanup owner lock if player dies
    hook.Add("PlayerDeath", "JOC_DoorOwnerCleanup_Death", function(ply)
        for groupKey, lock in pairs(DoorGroupLocks) do
            if lock and lock.owner == ply then
                UnlockGroupDoors(lock.siblings or {})
                RemoveGroupTimers(groupKey)
                ClearGroupLock(groupKey)
            end
        end
        ReleaseDoorPlayer(ply)
    end)

    -- Ensure doors have no default sounds set in their keyvalues on spawn
    hook.Add("OnEntityCreated", "JOC_DoorInitialize", function(ent)
        timer.Simple(0, function()
            if IsValid(ent) and doorClasses[ent:GetClass()] then
                ent:SetKeyValue("noise1", "")
                ent:SetKeyValue("noise2", "")
                ent:SetKeyValue("closesound", "")
                ent:SetKeyValue("opensound", "")

                -- Force one-way opening (forward only)
                ent:SetKeyValue("opendir", "1")

                -- Custom collision check for ShouldCollide hook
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

        local groupKey = GetDoorGroupKey(doorEnt)
        local siblings = GetDoorSiblings(doorEnt)

        RemoveGroupTimers(groupKey)
        SetGroupLock(groupKey, nil, siblings)

        for _, door in ipairs(siblings) do
            if IsValid(door) then
                door.JOC_ForcedOpen = true
                door.JOC_InteractionLock = true
                door:Fire("Open")
                door:EmitSound("tjoc/doors/SFX_DoorOpen.ogg", 75, 100, 1)
            end
        end

        print("[JOC] Doors " .. tostring(groupKey) .. " FORCED OPEN by AI.")
    end

    -- Force Close Logic (Called by AI)
    function JOC.Doors.ForceClose(doorEnt)
        if not IsValid(doorEnt) then return end

        local groupKey = GetDoorGroupKey(doorEnt)
        local siblings = GetDoorSiblings(doorEnt)

        RemoveGroupTimers(groupKey)
        SetGroupLock(groupKey, nil, siblings)

        for _, door in ipairs(siblings) do
            if IsValid(door) then
                door.JOC_ForcedOpen = nil
                door.JOC_InteractionLock = true
                door:SetKeyValue("speed", 300)
                door:Fire("Close")
                door:EmitSound("tjoc/doors/DoorSlam1.ogg", 85, 100, 1)
            end
        end

        local tk = SanitizeTimerKey(groupKey)
        timer.Create("JOC_DoorUnlock_" .. tk, 1, 1, function()
            UnlockGroupDoors(siblings)

            -- Release any player currently bound to this door group
            for _, p in ipairs(player.GetAll()) do
                if p:GetNWString("JOC_GlideDoorGroup", "") == groupKey then
                    ReleaseDoorPlayer(p)
                end
            end

            ClearGroupLock(groupKey)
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
                view.origin = LerpVector(FrameTime() * 10, pos, targetPos + eyeOffset)
                view.angles = LerpAngle(FrameTime() * 10, ang, targetAng)
            else
                view.origin = targetPos + eyeOffset
                view.angles = targetAng
            end

            return view
        end
    end)

    hook.Add("StartCommand", "JOC_DoorLockInput", function(ply, cmd)
        if not IsValid(ply) or not ply:GetNWBool("JOC_IsUsingDoor") then return end

        cmd:ClearButtons()
        cmd:ClearMovement()

        local targetVecAng = ply:GetNWVector("JOC_GlideAng")
        local targetAng = Angle(targetVecAng.x, targetVecAng.y, targetVecAng.z)

        if ply:GetNWBool("JOC_IsGliding") then
            cmd:SetViewAngles(targetAng)
        else
            cmd:SetViewAngles(targetAng)
        end
    end)
end

-- Cancel Auto-Close Logic (Used by Freddy Flash)
function JOC.Doors.CancelAutoClose(doorEnt)
    if not SERVER then return end
    if not IsValid(doorEnt) then return end

    local name = doorEnt:GetName() or ""
    local groupKey = name
    if string.find(name, "doubledoor") then
        groupKey = "lr_doubledoor"
    else
        local prefix = name:match("^(.-)%d*$")
        if prefix and prefix ~= "" then groupKey = prefix end
    end

    local tk = string.gsub(tostring(groupKey or "door"), "[^%w_]", "_")
    timer.Remove("JOC_DoorAutoClose_" .. tk)
end

-- Fail State: Force Open Center Doors (Slow Creak)
function JOC.Doors.TriggerFailState()
    if not SERVER then return end

    local centerDoors = { "lr_doubledoor1", "lr_doubledoor2" }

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