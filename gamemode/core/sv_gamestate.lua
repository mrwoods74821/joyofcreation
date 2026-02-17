-- Gamestate Manager
JOC = JOC or {}
JOC.Flashes = 0
JOC.AI = JOC.AI or {}
JOC.AI.OccupiedRooms = JOC.AI.OccupiedRooms or {}

if SERVER then
    function JOC.AI.GetRoomOccupant(room)
        return JOC.AI.OccupiedRooms[room]
    end

    function JOC.AI.ClaimRoom(room, occupant)
        JOC.AI.OccupiedRooms[room] = occupant
        print("[JOC] Room " .. room .. " claimed by " .. occupant)
    end

    function JOC.AI.ReleaseRoom(room)
        if JOC.AI.OccupiedRooms[room] then
            print("[JOC] Room " .. room .. " released by " .. JOC.AI.OccupiedRooms[room])
            JOC.AI.OccupiedRooms[room] = nil
        end
    end

    -- Shared occupancy/priority helpers
    function JOC.AI.GetFreddyRoomStage()
        if JOC.AI.Freddy and JOC.AI.Freddy.GetCurrentRoomAndStage then
            local room, stage = JOC.AI.Freddy.GetCurrentRoomAndStage()
            return room, stage or 0
        end
        return nil, 0
    end

    -- Bonnie/Foxy may share with Freddy unless Freddy is stage 3 on that room.
    function JOC.AI.CanBonnieOrFoxyUseRoom(room)
        if not room then return false end
        local freddyRoom, freddyStage = JOC.AI.GetFreddyRoomStage()
        if freddyRoom == room and (freddyStage or 0) >= 3 then
            return false
        end
        return true
    end

    -- Freddy cannot advance to stage 3 if Bonnie/Foxy are currently in this room.
    function JOC.AI.CanFreddyAdvanceToStage3(room)
        if not room then return false end
        local bonnieRoom = (JOC.AI.Bonnie and JOC.AI.Bonnie.GetCurrentRoom and JOC.AI.Bonnie.GetCurrentRoom()) or nil
        local foxyRoom = (JOC.AI.Foxy and JOC.AI.Foxy.GetCurrentRoom and JOC.AI.Foxy.GetCurrentRoom()) or nil

        if bonnieRoom == room then return false end
        if foxyRoom == room then return false end
        return true
    end

    function JOC.DespawnAllNPCs()
        if JOC.AI.Freddy and JOC.AI.Freddy.Stop then JOC.AI.Freddy.Stop() end
        if JOC.AI.Bonnie and JOC.AI.Bonnie.Stop then JOC.AI.Bonnie.Stop() end
        if JOC.AI.Foxy and JOC.AI.Foxy.Stop then JOC.AI.Foxy.Stop() end
    end

    util.AddNetworkString("JOC_UpdateFlashes")
    util.AddNetworkString("JOC_GFreddyLaugh")
    util.AddNetworkString("JOC_AmbienceChange")
    util.AddNetworkString("JOC_Camera_Disable")
    util.AddNetworkString("JOC_Camera_Enable")
    util.AddNetworkString("JOC_Camera_ForceExit")
    util.AddNetworkString("JOC_PhoneCall_Stop")

    function JOC.TriggerGlobalJumpscare(reason, attackerEnt, soundPath, delay)
        if JOC.RoundEnding then return end
        JOC.RoundEnding = true
        SetGlobalBool("JOC_HidePlayersDuringJumpscare", true)

        print("[JOC] GLOBAL JUMPSCARE TRIGGERED: " .. tostring(reason or "Unknown"))

        -- Force everyone out of cameras immediately
        net.Start("JOC_Camera_Disable")
        net.Broadcast()

        if IsValid(JOC.CameraUser) then
            net.Start("JOC_Camera_ForceExit")
            net.Send(JOC.CameraUser)
            JOC.CameraUser:SetNWBool("JOC_UsingCameras", false)
            JOC.CameraUser = nil
        end

        -- Optional audio cue (world + client global)
        if soundPath and soundPath ~= "" then
            if IsValid(attackerEnt) then
                attackerEnt:EmitSound(soundPath, 100, 100, 1, CHAN_AUTO, 0, 31)
            end

            net.Start("JOC_GFreddyLaugh")
            net.WriteString(soundPath)
            net.Broadcast()
        end

        local function FinishRoundNow()
            if JOC.DespawnAllNPCs then
                JOC.DespawnAllNPCs()
            end

            for _, ply in ipairs(player.GetHumans()) do
                if IsValid(ply) and ply:Alive() then
                    ply:Kill()
                end
            end

            hook.Run("JOC_GameStop")
        end

        local preDelay = math.max(tonumber(delay) or 0, 0)
        if preDelay > 0 then
            timer.Simple(preDelay, function()
                FinishRoundNow()
            end)
        else
            FinishRoundNow()
        end
    end
    
    local posterModel = "models/ofek105/tjoc_posters.mdl"
    local normalSkins = {0, 2, 4, 5}
    local powerOutSkins = {1, 3}

    function JOC.RandomizePosters(isPowerOut)
        local skins = isPowerOut and powerOutSkins or normalSkins
        for _, ent in ipairs(ents.FindByModel(posterModel)) do
            if IsValid(ent) then
                ent:SetSkin(table.Random(skins))
            end
        end
    end

    -- Fail Timer Logic
    -- Fail Timer Logic
    function JOC.StartFailTimer()
        -- DISABLED: Now handled by Freddy's AI (Door Presence)
        -- The fail state is only triggered if Freddy sits at the door for too long.
        if timer.Exists("JOC_Freddy_FailTimer") then timer.Remove("JOC_Freddy_FailTimer") end
    end

    function JOC.TriggerFailState()
        if JOC.FailStateTriggered then return end
        JOC.FailStateTriggered = true
        
        print("[JOC] !!! FAIL STATE TRIGGERED: Lights Out !!!")
        
        -- 1. Disable Cameras Completely
        net.Start("JOC_Camera_Disable")
        net.Broadcast()
        
        -- Kick Player from Cameras
        if IsValid(JOC.CameraUser) then
            print("[JOC] Forcing camera exit for " .. JOC.CameraUser:Nick())
            net.Start("JOC_Camera_ForceExit")
            net.Send(JOC.CameraUser)
            
            JOC.CameraUser:SetNWBool("JOC_UsingCameras", false)
            JOC.CameraUser = nil
        end
        
        -- Disable Phone System
        if timer.Exists("JOC_Phone_NextCall") then timer.Remove("JOC_Phone_NextCall") end
        
        -- Stop any active calls
        net.Start("JOC_PhoneCall_Stop")
        net.Broadcast()
        
        print("[JOC] Phone system disabled (Power Failure)")
        
        -- 1. Despawn all current NPCs (Freddy will be respawned at center in 5s)
        if JOC.DespawnAllNPCs then JOC.DespawnAllNPCs() end

        -- 2. Disable Cameras
        net.Start("JOC_Camera_Disable")
        net.Broadcast()

        -- 2. Force Freddy to Center Stage 3 (Delayed by 5s)
        timer.Simple(5, function()
            if JOC.AI.Freddy and JOC.AI.Freddy.TriggerFailStateAppearance then
                JOC.AI.Freddy.TriggerFailStateAppearance()
            end
        end)
        
        -- 3. Disable specific lights named 'tjoc_light' (Lua-native to avoid sv_cheats requirement)
        for _, ent in ipairs(ents.FindByName("tjoc_light")) do
            if IsValid(ent) then
                ent:Fire("TurnOff")
            end
        end

        -- 4. Lamp Props (Skin Change for Visual "Off" State)
        local lampModels = {
            "models/themask/sbmp/lights/indoor_standing/floor_lamp_modern_01_sg.mdl",
            "models/themask/sbmp/lights/indoor_hanging/genericceilinglight_a_sg.mdl"
        }
        for _, ent in ipairs(ents.GetAll()) do
            if IsValid(ent) and ent:GetClass() == "prop_dynamic" then
                local mdl = ent:GetModel()
                if mdl and table.HasValue(lampModels, mdl) then
                    -- Backup skin if not already done
                    if ent.JOC_DefaultSkin == nil then ent.JOC_DefaultSkin = ent:GetSkin() end
                    ent:SetSkin(1)
                end
            end
        end
        
        -- 5. Randomize Posters (Power out skins: 1 or 3)
        JOC.RandomizePosters(true)
        
        -- 5. Stop Fans/Rotating objects (Optional but usually part of power failure)
        for _, rot in ipairs(ents.FindByClass("func_rotating")) do
            rot:Fire("Stop")
        end

        -- 6. Stop Dust Particles (Specifically named particle_dust)
        for _, dust in ipairs(ents.FindByName("particle_dust")) do
            if dust:GetClass() == "func_dustmotes" then
                dust:Fire("TurnOff")
            end
        end


        -- 5. Lock Doors in Open State
        if JOC.Doors and JOC.Doors.TriggerFailState then
            JOC.Doors.TriggerFailState()
        end
        
        -- 6. Audio Atmosphere
        -- Play Power Outage Sound Global
        net.Start("JOC_GFreddyLaugh") -- Reusing this simple string net message for global sound
        net.WriteString("tjoc/animatronics/SFX_Office_PowerOut.ogg")
        net.Broadcast()
        
        -- Switch Ambience Loop
        JOC.ChangeAmbience(5)
        
        -- 7. Freddy's Final Phase (Delayed until 5s AFTER doors open)
        -- Total Delay: 5s (Idle) + 7s (Door Opening) + 5s (Waiting) = 17s
        timer.Simple(17, function()
            if JOC.AI and JOC.AI.Freddy and JOC.AI.Freddy.StartGenericFailState then
                JOC.AI.Freddy.StartGenericFailState()
            end
        end)
    end

    -- Reset on game start
    hook.Add("JOC_GameStart", "JOC_Gamestate_Reset", function()
        JOC.Flashes = 0
        JOC.FailStateTriggered = false
        JOC.RoundEnding = false
        SetGlobalBool("JOC_HidePlayersDuringJumpscare", false)
        JOC.AI.OccupiedRooms = {}
        
        -- Reset LightStyle to Normal ("m")
        engine.LightStyle(0, "m")
        
        net.Start("JOC_UpdateFlashes")
        net.WriteInt(0, 8)
        net.Broadcast()
        
        -- Reset ambience to initial state
        net.Start("JOC_AmbienceChange")
        net.WriteInt(1, 4)
        net.Broadcast()
        
        -- Re-enable Cameras
        net.Start("JOC_Camera_Enable")
        net.Broadcast()

        -- Reset lamp prop skins (Restore Default)
        local lampModels = {
            "models/themask/sbmp/lights/indoor_standing/floor_lamp_modern_01_sg.mdl",
            "models/themask/sbmp/lights/indoor_hanging/genericceilinglight_a_sg.mdl"
        }
        for _, ent in ipairs(ents.GetAll()) do
            if IsValid(ent) and ent:GetClass() == "prop_dynamic" then
                local mdl = ent:GetModel()
                if mdl and table.HasValue(lampModels, mdl) then
                    -- Restore original skin (1 stays 1, 0 stays 0)
                    ent:SetSkin(ent.JOC_DefaultSkin or 0)
                end
            end
        end

        -- Reset Posters (Normal skins: 0, 2, 4, 5)
        JOC.RandomizePosters(false)

        -- Start the timer
        JOC.StartFailTimer()
    end)

    hook.Add("JOC_GameStop", "JOC_Gamestate_ClearJumpscareHideFlag", function()
        JOC.RoundEnding = false
        SetGlobalBool("JOC_HidePlayersDuringJumpscare", false)
    end)

    -- Capture default skins on map load
    hook.Add("InitPostEntity", "JOC_CaptureLampSkins", function()
        local lampModels = {
            "models/themask/sbmp/lights/indoor_standing/floor_lamp_modern_01_sg.mdl",
            "models/themask/sbmp/lights/indoor_hanging/genericceilinglight_a_sg.mdl"
        }
        for _, ent in ipairs(ents.GetAll()) do
            if IsValid(ent) and ent:GetClass() == "prop_dynamic" then
                local mdl = ent:GetModel()
                if mdl and table.HasValue(lampModels, mdl) then
                    ent.JOC_DefaultSkin = ent:GetSkin()
                end
            end
        end
        
        -- Initial Poster Randomization
        JOC.RandomizePosters(false)
    end)

    function JOC.GetCurrentPhaseParams()
        local flashes = JOC.Flashes
        local phase = 1
        if flashes >= 9 then phase = 4
        elseif flashes >= 6 then phase = 3
        elseif flashes >= 3 then phase = 2
        end
        return JOC.Config.Difficulty[phase]
    end

    function JOC.AddFlash(doorEnt)
        local prevFlashes = JOC.Flashes
        JOC.Flashes = JOC.Flashes + 1
        print("[JOC] Freddy Flashed! Total: " .. JOC.Flashes .. "/12")

        -- Reset Fail Timer on success
        JOC.StartFailTimer()

        -- Network update to clients
        net.Start("JOC_UpdateFlashes")
        net.WriteInt(JOC.Flashes, 8)
        net.Broadcast()

        -- Dynamic Activation (If a flash triggers a new AI phase)
        if prevFlashes < 3 and JOC.Flashes >= 3 then
            print("[JOC] PHASE 2 REACHED: Activating Bonnie in 60s.")
            timer.Simple(60, function()
                if JOC.AI.Bonnie and JOC.AI.Bonnie.Start then JOC.AI.Bonnie.Start() end
            end)
        end
        if prevFlashes < 6 and JOC.Flashes >= 6 then
            print("[JOC] PHASE 3 REACHED: Activating Foxy.")
            if JOC.AI.Foxy and JOC.AI.Foxy.Start then JOC.AI.Foxy.Start() end
        end

        -- Golden Freddy Laughs (Decoupled trigger)
        local gfLaughs = {
            [2] = "tjoc/animatronics/gfreddy/gfreddy_laugh.ogg",
            [4] = "tjoc/animatronics/gfreddy/gfreddy_laugh2.ogg",
            [6] = "tjoc/animatronics/gfreddy/gfreddy_laugh3.ogg",
            [8] = "tjoc/animatronics/gfreddy/gfreddy_laugh4.ogg",
            [9] = "tjoc/animatronics/gfreddy/gfreddy_laugh5.ogg",
            [10] = "tjoc/animatronics/gfreddy/gfreddy_laugh6.ogg",
            [12] = "tjoc/animatronics/gfreddy/gfreddy_laugh7.ogg"
        }

        local laughPath = gfLaughs[JOC.Flashes]
        if laughPath then
            print("[JOC] Golden Freddy Laugh Prepared: " .. JOC.Flashes)
            -- Return the path for the AI to handle timing
            return laughPath
        end

        -- Ambience Changes
        if JOC.Flashes == 6 then
            JOC.ChangeAmbience(2)
        elseif JOC.Flashes == 9 then
            JOC.ChangeAmbience(3)
        elseif JOC.Flashes == 11 then
            JOC.ChangeAmbience(4)
        end

        -- Win Condition
        if JOC.Flashes >= 12 then
            print("[JOC] WIN CONDITION MET: 12 Flashes reached.")
            JOC.DespawnAllNPCs()
        end
    end

    function JOC.ChangeAmbience(index)
        print("[JOC] Changing Ambience to: " .. index)
        net.Start("JOC_AmbienceChange")
        net.WriteInt(index, 4)
        net.Broadcast()
    end
end
