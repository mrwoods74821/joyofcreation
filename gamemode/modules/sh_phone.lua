-- Phone Call System
JOC = JOC or {}
JOC.Phone = JOC.Phone or {}

if SERVER then
    util.AddNetworkString("JOC_PhoneCall_Start")
    util.AddNetworkString("JOC_PhoneCall_Stop")
    util.AddNetworkString("JOC_PhoneCall_Skip")
    util.AddNetworkString("JOC_PhoneCall_Finished")

    local CallQueue = {
        "tjoc/player/calls/call - main.wav",
        "tjoc/player/calls/call - bonnie.wav"
    }
    local currentCallIndex = 1

    local function StartCall()
        local callPath = CallQueue[currentCallIndex]
        if not callPath then return end

        -- Find the phone prop
        local phone = nil
        for _, ent in ipairs(ents.FindByClass("prop_dynamic")) do
            if ent:GetName() == "phone" then
                phone = ent
                break
            end
        end

        if not IsValid(phone) then 
            print("[JOC] Phone Call Error: 'phone' prop not found!")
            return 
        end

        net.Start("JOC_PhoneCall_Start")
        net.WriteEntity(phone)
        net.WriteString(callPath)
        net.Broadcast()

        phone.JOC_Calling = true
        phone.JOC_SkipEndTime = CurTime() + 30
        print("[JOC] Phone Call Started: " .. callPath .. " (Skip allowed for 30s)")
    end

    local function QueueNextCall()
        if timer.Exists("JOC_Phone_NextCall") then timer.Remove("JOC_Phone_NextCall") end
        
        currentCallIndex = currentCallIndex + 1
        if CallQueue[currentCallIndex] then
            -- if next call is #2 (Bonnie), wait for special condition
            if currentCallIndex == 2 and not JOC.Phone.BonnieConditionMet then
                print("[JOC] Phone System: Waiting for Bonnie interaction before scheduling Call #2...")
                return
            end
            
            print("[JOC] Scheduling next phone call (#" .. currentCallIndex .. ") in 180 seconds...")
            timer.Create("JOC_Phone_NextCall", 180, 1, function()
                StartCall()
            end)
        end
    end
    
    function JOC.Phone.TriggerBonnieCall()
        if JOC.Phone.BonnieConditionMet then return end
        JOC.Phone.BonnieConditionMet = true
        
        -- If we are currently "waiting" at index 2 (meaning call 1 finished long ago), schedule it now
        if currentCallIndex == 2 and not timer.Exists("JOC_Phone_NextCall") and not (IsValid(currentPhone) and currentPhone.JOC_Calling) then
            print("[JOC] Bonnie Event Triggered! Scheduling Call #2 in 10 seconds...")
            timer.Create("JOC_Phone_NextCall", 10, 1, function()
                StartCall()
            end)
        end
    end

    -- Trigger 5 seconds after joc_play is called (game start)
    hook.Add("PlayerSpawn", "JOC_PhoneStartCheck", function(ply)
        -- We only want to trigger this once per game session usually, 
        -- but for simplicity we'll trigger it after the first player spawns/plays.
    end)

    local callTriggered = false
    function JOC.Phone.TriggerCall(delay)
        if callTriggered then return end
        callTriggered = true
        
        currentCallIndex = 1 -- Reset to first call
        timer.Simple(delay or 5, StartCall)
    end

    function JOC.Phone.SyncPlayer(ply)
        if not IsValid(ply) then return end
        
        -- If a call is currently active on the phone prop
        local phone = nil
        for _, ent in ipairs(ents.FindByClass("prop_dynamic")) do
            if ent:GetName() == "phone" then
                phone = ent
                break
            end
        end

        if IsValid(phone) and phone.JOC_Calling then
            net.Start("JOC_PhoneCall_Start")
            net.WriteEntity(phone)
            net.WriteString(CallQueue[currentCallIndex] or "")
            net.Send(ply)
        end
    end

    hook.Add("PlayerInitialSpawn", "JOC_PhoneSyncOnJoin", function(ply)
        -- Delayed slightly to ensure client is ready to receive net messages
        timer.Simple(2, function()
            if IsValid(ply) then JOC.Phone.SyncPlayer(ply) end
        end)
    end)

    net.Receive("JOC_PhoneCall_Finished", function(len, ply)
        print("[JOC] Phone Call Finished Naturally (" .. (CallQueue[currentCallIndex] or "unknown") .. ")")
        QueueNextCall()
    end)

    net.Receive("JOC_PhoneCall_Skip", function(len, ply)
        print("[JOC] Phone Call Skipped by " .. ply:Nick())
        
        local phone = nil
        for _, ent in ipairs(ents.FindByClass("prop_dynamic")) do
            if ent:GetName() == "phone" then
                phone = ent
                break
            end
        end

        if IsValid(phone) then
            if phone.JOC_SkipEndTime and CurTime() > phone.JOC_SkipEndTime then
                print("[JOC] Skip rejected: Window expired")
                return 
            end
            phone.JOC_Calling = false
        end

        net.Start("JOC_PhoneCall_Stop")
        net.Broadcast()
        
        QueueNextCall()
    end)
end

if CLIENT then
    local currentSound = nil
    local currentPhone = nil
    local currentStation = nil

    function JOC.PausePhone()
        if currentStation and currentStation.Pause then
            currentStation:Pause()
        end
    end

    function JOC.ResumePhone()
        if currentStation and currentStation.Play then
            currentStation:Play()
        end
    end

    net.Receive("JOC_PhoneCall_Start", function()
        currentPhone = net.ReadEntity()
        local soundPath = "sound/" .. net.ReadString() -- PlayFile needs sound/ prefix for local files usually, or check path

        if IsValid(currentPhone) then
            print("[JOC] Client: Starting Phone Call Sound: " .. soundPath)
            
            sound.PlayFile(soundPath, "noplay", function(station, errCode, errStr)
                if IsValid(station) then
                    currentStation = station
                    station:SetVolume(0) -- Start at 0, managed in Think
                    
                    if JOC.PauseMenuOpen then
                        station:Pause()
                        print("[JOC] Phone Call loaded but staying PAUSED (Menu Open)")
                    else
                        station:Play()
                        print("[JOC] Phone Call loaded and PLAYING")
                    end
                else
                    print("[JOC] Phone Call PlayFile Error: ", errStr)
                end
            end)

            currentSound = soundPath
            currentPhone.JOC_Calling = true
            currentPhone.JOC_SkipEndTime = CurTime() + 30
        else
            print("[JOC] Client Error: Received Phone Call Start but phone entity is invalid!")
        end
    end)

    net.Receive("JOC_PhoneCall_Stop", function()
        print("[JOC] Client: Stopping Phone Call Sound")
        if currentStation then
            currentStation:Stop()
            currentStation = nil
        elseif IsValid(currentPhone) and currentSound then
            -- Fallback
            currentPhone:StopSound(currentSound)
        end

        if IsValid(currentPhone) then
            currentPhone.JOC_Calling = false
        end
        currentSound = nil
        currentPhone = nil
    end)

    -- 3D2D UI
    surface.CreateFont("JOC_PhoneSkip", {
        font = "Inter",
        size = 48,
        weight = 800,
        antialias = true
    })

    hook.Add("PostDrawTranslucentRenderables", "JOC_PhoneUI", function()
        if not IsValid(currentPhone) or not currentPhone.JOC_Calling then return end
        if currentPhone.JOC_SkipEndTime and CurTime() > currentPhone.JOC_SkipEndTime then return end

        local pos = currentPhone:GetPos() + Vector(0, 0, 12) -- Lowered slightly
        
        local ang
        -- Always billboard towards the local player, even if they are in cameras (so they can see "Press X to Skip" if they look at the phone prop in the view?? Actually no, usually if in camera view you can't see the phone prop naturally unless the camera sees it)
        -- Assuming the 'view' is from the monitor, we want the text to be readable if you are standing near the phone.
        -- If you are ON the cameras, you are technically looking at the monitor screen.
        -- So simpler logic: Always face the LocalPlayer's eyes.
        
        local eyeAng = LocalPlayer():EyeAngles()
        ang = Angle(0, eyeAng.y - 90, 90)

        -- Do not display if focused on cameras
        if JOC.Cameras and JOC.Cameras.IsFocused then return end

        cam.Start3D2D(pos, ang, 0.05)
            draw.SimpleText("PRESS X TO SKIP", "JOC_PhoneSkip", 0, 0, Color(255, 255, 255, 200), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        cam.End3D2D()

        -- Add a dim light so the prop is visible
        local dlight = DynamicLight(currentPhone:EntIndex())
        if dlight then
            dlight.pos = pos + Vector(0, 0, 5)
            dlight.r = 255
            dlight.g = 255
            dlight.b = 255
            dlight.brightness = 0.5 -- Reduced intensity
            dlight.Decay = 1000
            dlight.Size = 64 -- Reduced size
            dlight.DieTime = CurTime() + 1
        end
    end)

    -- Input & Spatialization Handling
    local nextSkip = 0
    hook.Add("Think", "JOC_PhoneSystemUpdate", function()
        if IsValid(currentStation) and IsValid(currentPhone) then
            -- Manual 3D Simulation for Stereo Files
            local dist = LocalPlayer():GetPos():Distance(currentPhone:GetPos())
            local maxDist = 600 -- Sharper range
            local linearVol = math.Clamp(1 - (dist / maxDist), 0, 1)
            local vol = linearVol * linearVol -- Quadratic falloff for more realistic depth
            
            -- Apply volume
            currentStation:SetVolume(vol)
            
            -- Recovery if station was PAUSED (e.g. by menu) and menu is now closed
            if not JOC.PauseMenuOpen and currentStation:GetState() == GMOD_CHANNEL_PAUSED then
                currentStation:Play()
            end
        end

        if IsValid(currentPhone) and currentPhone.JOC_Calling then
            if currentPhone.JOC_SkipEndTime and CurTime() > currentPhone.JOC_SkipEndTime then return end
            
            if input.IsKeyDown(KEY_X) and CurTime() > nextSkip then
                nextSkip = CurTime() + 1
                print("[JOC] Client: Requesting Skip")
                net.Start("JOC_PhoneCall_Skip")
                net.SendToServer()
            end
        end

        -- Detect Natural Finish
        if IsValid(currentStation) and currentStation:GetState() == GMOD_CHANNEL_STOPPED then
            print("[JOC] Client: Phone Call finished naturally")
            currentStation = nil
            if IsValid(currentPhone) then currentPhone.JOC_Calling = false end
            
            net.Start("JOC_PhoneCall_Finished")
            net.SendToServer()
        end
    end)
end
