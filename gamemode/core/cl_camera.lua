JOC = JOC or {}
JOC.Cameras = JOC.Cameras or {}

-- Camera Resolution
local resW, resH = 1295, 675

-- Create the Render Target
local camRT = GetRenderTarget( "JOC_CameraRT", resW, resH )
local camMat = CreateMaterial( "JOC_CameraMat", "UnlitGeneric", {
    ["$basetexture"] = camRT:GetName(),
    ["$vertexcolor"] = 1,
    ["$vertexalpha"] = 0 -- Disable vertex alpha to ensure opacity
} )

-- Camera HUD Font
surface.CreateFont( "JOC_CameraHUD", {
    font = "Digital-7",
    size = 32,
    weight = 400,
    antialias = true
} )

surface.CreateFont( "JOC_CameraHUD_Small", {
    font = "Digital-7",
    size = 20,
    weight = 400,
    antialias = true
} )

-- Interaction & View State
local isFocused = false
local currentView = math.random( 0, 2 ) -- Randomized start (0: Center, 1: Left, 2: Right)
JOC.Cameras.CurrentView = currentView -- Global Export
local focusLerp = 0
local flashAlpha = 0 -- Power-on flash
local staticFade = 1 -- Multiplier for static transparency
local isCursorActive = false -- Right-click toggle for virtual cursor
local cursorX, cursorY = 0, 0 -- Virtual cursor position (HUD space)
local cursorAlpha = 100 -- Virtual cursor opacity
local lastClickTime = 0 -- Click cooldown
local foxyStareTime = 0 -- 3s threshold
local foxyEntAttached = NULL -- For local eye visuals
local bonnieShakeTime = 0 -- Hold Bonnie jitter duration
local originalAngles = Angle( 0, 0, 0 ) -- Store angles before focusing

JOC.CamerasDisabled = false -- Fail State Flag

-- Per-Camera Static Data
local camStaticData = {
    [0] = { lockTime = 0, type = "" },
    [1] = { lockTime = 0, type = "" },
    [2] = { lockTime = 0, type = "" }
}

-- Camera Data
local camData = {
    [0] = { pos = Vector( 72.928055, -350.159821, 120.337242 ), ang = Angle( 40.870518, -40.639404, 0 ), pitch = 0, yaw = 0, zoom = 0 },   -- CENTER
    [1] = { pos = Vector( 334.092651, -227.128387, 138.703232 ), ang = Angle( 45.243080, -38.758633, 0 ), pitch = 0, yaw = 0, zoom = 0 },  -- LEFT
    [2] = { pos = Vector( -106.232803, -227.454391, 115.013008 ), ang = Angle( 40.647778, -116.558777, 0 ), pitch = 0, yaw = 0, zoom = 0 } -- RIGHT
}

-- Interactive Camera State
local camOffsetPitch, camOffsetYaw = 0, 0
local targetCamPitch, targetCamYaw = 0, 0
local camZoom, targetZoom = 0, 0 -- 0 is far, 1 is zoomed in

-- Navigation UI Constants
local navY = -resH / 2 + 40
local navLX = -resW / 2 + 40
local navRX = resW / 2 - 40

-- Interaction UI Transformation
local uiPos = Vector( 127.133072, 36.621956, 71.230270 )
local uiAng = Angle( 0, 0, 90 ) -- Based on "-90 angle", assuming vertical display

-- Bonnie Logic
local bonnieActiveCam = -1
local bonnieEnt = NULL
local brokenCameras = {} -- [camID] = endTime

net.Receive("JOC_Bonnie_State", function()
    bonnieActiveCam = net.ReadInt(4)
    bonnieEnt = net.ReadEntity()
end)

-- Foxy Logic
local foxyActiveCam = -1
local foxyEnt = NULL

net.Receive("JOC_Foxy_State", function()
    foxyActiveCam = net.ReadInt(4)
    foxyEnt = net.ReadEntity()
    
    -- Update the attached entity reference for stun detection
    if IsValid(foxyEnt) then
        foxyEntAttached = foxyEnt
        print("[JOC] Client: Foxy spawned at camera " .. foxyActiveCam)
    else
        foxyEntAttached = NULL
        foxyStareTime = 0
        print("[JOC] Client: Foxy despawned")
    end
end)

local brokenCamSounds = {} -- [camID] = IGMODAudioChannel (Looping TVStatic)

net.Receive("JOC_Bonnie_LookedAt", function()
    local camID = net.ReadInt(4)
    brokenCameras[camID] = CurTime() + 30 -- Break for 30s
    
    -- Play Interface Glitch & Punch (Audible through monitor)
    surface.PlaySound("tjoc/player/tv/SFX_TextGlitch.ogg")
    if isFocused then
        surface.PlaySound("tjoc/sfx_punch.ogg")
    end

    -- Start Looping Static for this specific camera
    if not brokenCamSounds[camID] then
        sound.PlayFile("sound/tjoc/player/tv/SFX_TVStatic.ogg", "noplay", function(station, err, errStr)
            if IsValid(station) then
                station:EnableLooping(true)
                station:SetVolume(1) -- Start at full volume, managed in Think hook
                station:Play()
                brokenCamSounds[camID] = station
                print("[JOC] Started Static Loop for Camera: ", camID)
            else
                print("[JOC] Static Sound Error: ", errStr)
            end
        end)
    end
end)

net.Receive("JOC_Bonnie_AttackStart", function()
    -- Sound is also handled server-side (EmitSound on NPC) for 3D depth,
    -- but we play it here at the monitor for audibility.
    if isFocused then
        surface.PlaySound("tjoc/xscream.ogg")
        bonnieShakeTime = CurTime() + 2.0 -- Intense shake for 2s
    end
end)

-- Render the camera view to the RT
hook.Add( "RenderScene", "JOC_CameraRender", function( origin, angles, fov )
    if JOC.CamerasDisabled then return end -- Don't render if power is out
    
    local ply = LocalPlayer()
    if not IsValid(ply) then return end
    
    -- Performance optimization: Only render if reasonably close or focused
    local dist = ply:GetPos():Distance( uiPos )
    if dist > 500 and not isFocused then return end

    local oldRT = render.GetRenderTarget()
    
    local data = camData[currentView] or camData[0]
    
    -- VOLUMETRIC FIX: Update depth for volumetrics from camera perspective
    if VOLUMETRIC_DepthPass then
        VOLUMETRIC_DepthPass({
            origin = data.pos,
            angles = data.ang,
            x = 0, y = 0,
            w = ScrW(), h = ScrH(),
            fov = 90, -- Default camera FOV
            drawviewmodel = false
        })
    end

    -- Check if broken
    if (brokenCameras[currentView] or 0) > CurTime() then
        render.SetRenderTarget( camRT )
        render.Clear( 0, 0, 0, 255 ) -- Black Screen
        render.SetRenderTarget( oldRT )
        return
    end

    -- Dynamic angles and FOV based on mouse offsets and zoom
    local dynamicAng = data.ang + Angle( camOffsetPitch, camOffsetYaw, 0 )
    local dynamicFOV = Lerp( camZoom, 75, 30 ) -- Range from 75 to 30 FOV
    
    local view = {
        x = 0,
        y = 0,
        w = resW,
        h = resH,
        origin = data.pos,
        angles = dynamicAng,
        fov = dynamicFOV,
        drawhud = false,
        drawmonitors = true,
        drawviewmodel = false
    }

    render.SetRenderTarget( camRT )
    render.Clear( 0, 0, 0, 255 )
    render.RenderView( view )
    
    -- Apply Black & White Effect
    DrawColorModify( {
        [ "$pp_colour_addr" ] = 0,
        [ "$pp_colour_addg" ] = 0,
        [ "$pp_colour_addb" ] = 0,
        [ "$pp_colour_brightness" ] = 0,
        [ "$pp_colour_contrast" ] = 1.1, -- Slight contrast boost
        [ "$pp_colour_colour" ] = 0, -- Zero saturation
        [ "$pp_colour_mulr" ] = 0,
        [ "$pp_colour_mulg" ] = 0,
        [ "$pp_colour_mulb" ] = 0
    } )
    
    render.SetRenderTarget( oldRT )
end )

-- Interaction Variables
local interactDist = 180 

-- Helper to check if player is looking at the UI
local function IsLookingAtUI(ply)
    local plyPos = ply:EyePos()
    local dirToUI = (uiPos - plyPos):GetNormalized()
    local aimDir = ply:GetAimVector()
    
    -- Check if the player is looking generally towards the center of the UI
    return aimDir:Dot(dirToUI) > 0.96 -- Approximately 16 degrees FOV around the center
end

-- Ambient Sound Management
local humSound, stutterSound
local humLoading, stutterLoading = false, false

local function InitAmbientSounds()
    local ply = LocalPlayer()
    if not IsValid(ply) then return end

    if not humSound and not humLoading then
        humLoading = true
        sound.PlayFile( "sound/tjoc/player/tv/SFX_Office_ComputerNoise.ogg", "3d noplay", function( station, errCode, errStr )
            if IsValid( station ) then
                station:EnableLooping( true )
                station:SetPos( uiPos )
                station:Set3DFadeDistance( 90, 900 ) -- Reduced radius (~400 units)
                station:SetVolume( 1.0 )
                if not JOC.PauseMenuOpen then station:Play() end
                humSound = station
            else
                print( "JOC Hum Error: ", errStr )
            end
            humLoading = false
        end )
    end
end

function JOC.PauseCameraSounds()
    if IsValid(humSound) then humSound:Pause() end
    if IsValid(stutterSound) then stutterSound:Pause() end
    for camID, station in pairs(brokenCamSounds) do
        if IsValid(station) then station:Pause() end
    end
end

function JOC.ResumeCameraSounds()
    if IsValid(humSound) then humSound:Play() end
    if isFocused and IsValid(stutterSound) then stutterSound:Play() end
    for camID, station in pairs(brokenCamSounds) do
        -- Only play if it's the current view and focused (matching the Think logic)
        if IsValid(station) then station:Play() end
    end
end

hook.Add( "PostDrawOpaqueRenderables", "JOC_CameraTVDraw", function()
    local ply = LocalPlayer()
    if not IsValid(ply) then return end

    local dist = ply:GetPos():Distance( uiPos )

    -- Draw the 3D2D on the specified world position
    cam.Start3D2D( uiPos, uiAng, 0.05 )
        -- 1. PERSISTENT BLACKOUT CHECK: Early return to make UI invisible
        if JOC.CamerasDisabled then 
            cam.End3D2D()
            return 
        end

        -- Draw solid background first
        surface.SetDrawColor( 0, 0, 0, 255 )
        surface.DrawRect( -resW / 2, -resH / 2, resW, resH )

        -- Draw the camera feed and static
        -- Draw the camera feed (ONLY IF FOCUSED)
        if isFocused and not JOC.CamerasDisabled then
            surface.SetMaterial( camMat )
            surface.SetDrawColor( 255, 255, 255, 255 )
            surface.DrawTexturedRect( -resW / 2, -resH / 2, resW, resH )
        end

        -- Background Signal Loss (Behind Procedural Noise)
        if isFocused and staticFade > 1.2 and not JOC.CamerasDisabled then
            local intensity = math.Clamp( (staticFade - 1) / 10, 0, 1 )
            local sData = camStaticData[currentView]
            
            -- Solid Backdrop (Gray by default, Black for Foxy/Freddy static)
            if sData and (sData.type == "Foxy" or sData.type == "Freddy") then
                surface.SetDrawColor( 0, 0, 0, 255 * intensity )
            else
                surface.SetDrawColor( 40, 40, 40, 255 * intensity )
            end
            surface.DrawRect( -resW / 2, -resH / 2, resW, resH )
        end

        -- Procedural TV Static        -- Static Fade Logic
        if not JOC.CamerasDisabled then
            local curStaticAlpha = isFocused and staticFade or 1
        
        -- 1. Scanlines (Background Layer) - MOVED TO TOP OF OVERLAY LAYER

        -- 2. Large static bands
        for i = 1, 8 do
            local bw = math.random( 50, 200 )
            local bh = math.random( 1, 3 )
            local bx = math.random( -resW / 2, resW / 2 - bw )
            local by = math.random( -resH / 2, resH / 2 - bh )
            local alpha = math.random( 5, 15 )
            surface.SetDrawColor( 255, 255, 255, alpha * curStaticAlpha )
            surface.DrawRect( bx, by, bw, bh )
        end

        -- Static dots
        surface.SetDrawColor( 255, 255, 255, 8 * curStaticAlpha )
        for i = 1, 150 do
            local x = math.random( -resW / 2, resW / 2 )
            local y = math.random( -resH / 2, resH / 2 )
            surface.DrawRect( x, y, 1, 1 )
        end

        -- Vertical scanline
        local scanY = ( CurTime() * 100 ) % resH
        surface.SetDrawColor( 255, 255, 255, 10 * curStaticAlpha )
        surface.DrawRect( -resW / 2, -resH / 2 + scanY, resW, 2 )

        -- Opaque Transition Noise Burst (On top of backdrop)
        if isFocused and staticFade > 1.2 then
            local intensity = math.Clamp( (staticFade - 1) / 10, 0, 1 )
            surface.SetDrawColor( 255, 255, 255, 255 * intensity )
            for i = 1, 400 do 
                local x = math.random( -resW / 2, resW / 2 )
                local y = math.random( -resH / 2, resH / 2 )
                local size = math.random( 1, 4 )
                surface.DrawRect( x, y, size, size )
            end
        end

        -- Power-on Flash Effect
        if flashAlpha > 1 then
            surface.SetDrawColor( 255, 255, 255, flashAlpha )
            surface.DrawRect( -resW / 2, -resH / 2, resW, resH )
        end

        -- Camera HUD Overlay (ONLY IF FOCUSED)
        if isFocused then
            local hudY = resH / 2 - 55
            local hudColor = Color( 220, 220, 220, 180 )
            
            -- Set Font
            surface.SetFont( "JOC_CameraHUD" )
            surface.SetTextColor( hudColor.r, hudColor.g, hudColor.b, hudColor.a )

            -- Left: F/, ISO, and Telemetry (PAN/TILT)
            surface.SetTextPos( -resW / 2 + 50, hudY )
            surface.DrawText( "F/ 2.8" )
            
            surface.SetTextPos( -resW / 2 + 180, hudY )
            surface.DrawText( "ISO 400" )

            local panText = "PAN " .. (camOffsetYaw >= 0 and "+" or "") .. math.Round( camOffsetYaw ) .. "°"
            surface.SetTextPos( -resW / 2 + 310, hudY )
            surface.DrawText( panText )

            local tiltText = "TILT " .. (camOffsetPitch >= 0 and "+" or "") .. math.Round( camOffsetPitch ) .. "°"
            surface.SetTextPos( -resW / 2 + 450, hudY ) -- Side by side with PAN
            surface.DrawText( tiltText )
        end -- Ends isFocused

        -- Procedural TV Scanlines (FRONT LAYER - MOVED HERE)
        surface.SetDrawColor( 0, 0, 0, 100 * curStaticAlpha ) -- Stronger dark lines
        local lineGap = 4
        for i = 0, resH, lineGap do
            surface.DrawRect( -resW / 2, -resH / 2 + i, resW, 1 )
        end
        end -- End JOC.CamerasDisabled check

        -- Camera HUD Overlay (ONLY IF FOCUSED)
        if isFocused and not JOC.CamerasDisabled then
            local hudY = resH / 2 - 55
            local hudColor = Color( 220, 220, 220, 180 )
            local centerX = 0

            -- Center: Exposure Meter
            local meterX = centerX + 60
            local meterY = hudY + 18
            local meterW = 280
            
            surface.SetDrawColor( hudColor )
            surface.DrawRect( meterX, meterY + 5, meterW, 2 ) -- Main Bar
            
            surface.SetFont( "JOC_CameraHUD_Small" )
            for i = -3, 3 do
                local tx = meterX + ( (i + 3) / 6 ) * meterW
                surface.DrawRect( tx - 1, meterY - 2, 2, 12 ) -- Ticks
                
                local txt = (i > 0 and "+" or "") .. i
                local tw, th = surface.GetTextSize( txt )
                surface.SetTextPos( tx - tw / 2, meterY - 22 )
                surface.DrawText( txt )

                if i < 3 then
                    for j = 1, 2 do
                        local stx = tx + ( j / 3 ) * ( meterW / 6 )
                        surface.DrawRect( stx, meterY + 3, 1, 5 )
                    end
                end
            end
            -- Indicator (Dynamic based on Zoom)
            local zoomMapped = math.Remap( camZoom, 0, 1, -3, 3 )
            local pointerPos = meterX + ( (zoomMapped + 3) / 6 ) * meterW
            surface.SetDrawColor( 255, 255, 255, 255 )
            surface.DrawRect( pointerPos - 2, meterY + 8, 4, 14 )

            -- Right: Battery
            local batX = resW / 2 - 130
            local batY = hudY + 6
            local batW, batH = 65, 30
            surface.SetDrawColor( hudColor )
            surface.DrawOutlinedRect( batX, batY, batW, batH, 2 )
            surface.DrawRect( batX + batW, batY + batH / 4, 4, batH / 2 )
            
            for i = 0, 3 do
                surface.DrawRect( batX + 5 + i * 14, batY + 5, 11, batH - 10 )
            end

            -- Navigation UI (Top Corners) - ONLY IF CURSOR IS ACTIVE
            if isCursorActive then
                local uiColor = Color( 220, 220, 220, 200 )
                surface.SetFont( "JOC_CameraHUD" )
                surface.SetTextColor( uiColor )

                -- Determine Dynamic Labels
                local leftText, rightText = "LEFT", "RIGHT"
                if currentView == 1 then -- Currently LEFT
                    leftText, rightText = "RIGHT", "CENTER"
                elseif currentView == 2 then -- Currently RIGHT
                    leftText, rightText = "CENTER", "LEFT"
                end

                -- Left Corner Indicator
                local lw, lh = surface.GetTextSize( leftText )
                
                -- Arrow Triangle (Left)
                local lArrow = {
                    { x = navLX, y = navY + lh / 2 },
                    { x = navLX + 20, y = navY },
                    { x = navLX + 20, y = navY + lh }
                }
                draw.NoTexture()
                surface.SetDrawColor( uiColor )
                surface.DrawPoly( lArrow )
                
                surface.SetTextPos( navLX + 30, navY )
                surface.DrawText( leftText )

                -- Right Corner Indicator
                local rw, rh = surface.GetTextSize( rightText )
                
                -- Arrow Triangle (Right)
                local rArrow = {
                    { x = navRX, y = navY + rh / 2 }, -- Tip
                    { x = navRX - 20, y = navY + rh }, -- Back Bottom
                    { x = navRX - 20, y = navY }      -- Back Top
                }
                draw.NoTexture() -- Reset material state before DrawPoly
                surface.DrawPoly( rArrow )
                
                surface.SetTextPos( navRX - rw - 35, navY ) -- Slight adjust to spacing
                surface.DrawText( rightText )

                -- Virtual Cursor Rendering
                local distLeft = math.sqrt( (cursorX - (navLX + 10))^2 + (cursorY - (navY + lh/2))^2 )
                local distRight = math.sqrt( (cursorX - (navRX - 10))^2 + (cursorY - (navY + rh/2))^2 )
                local isHovering = (distLeft < 100 or distRight < 100)
                
                cursorAlpha = Lerp( RealFrameTime() * 10, cursorAlpha, isHovering and 220 or 100 )
                
                surface.SetDrawColor( 220, 220, 220, cursorAlpha )
                draw.NoTexture()
                
                -- Simple Circle for Cursor
                local segments = 12
                local radius = 8
                local cursorPoly = {}
                for i = 0, segments do
                    local a = math.rad( ( i / segments ) * 360 )
                    table.insert( cursorPoly, { x = cursorX + math.cos( a ) * radius, y = cursorY + math.sin( a ) * radius } )
                end
                surface.DrawPoly( cursorPoly )
            end
        end
    cam.End3D2D()
end )

-- Broadcasted Foxy Scream Listener
net.Receive("JOC_Foxy_Scream", function()
    -- Play globally at full volume to simulate "through the cameras"
    surface.PlaySound("tjoc/SFX_PigSUPERMAD.ogg")
end)

-- Unified Think Hook for Camera Interaction & Logic
hook.Add( "Think", "JOC_CameraInteraction_Think", function()
    local ply = LocalPlayer()
    if not IsValid(ply) then return end

    -- 1. Initialize sounds if needed
    InitAmbientSounds()

    -- 2. Manage Persistent Hum
    if IsValid( humSound ) then
        if JOC.PauseMenuOpen or JOC.CamerasDisabled then
            humSound:Pause()
        else
            humSound:SetPos( uiPos )
            humSound:Play() -- Use Play() to resume in GMod
        end
    else
        humSound = nil
    end

    -- 3. Manage Conditional Stutter
    if isFocused then
        if not stutterSound and not stutterLoading then
            stutterLoading = true
            sound.PlayFile( "sound/tjoc/player/tv/SFX_Office_Camera_Stutter.ogg", "3d noplay", function( station, errCode, errStr )
                if IsValid( station ) then
                    station:EnableLooping( true )
                    station:SetPos( uiPos )
                    station:Set3DFadeDistance( 30, 300 ) -- Reduced radius for stutter
                    station:SetVolume( 1.0 )
                    station:Play()
                    stutterSound = station
                else
                    print( "JOC Stutter Error: ", errStr )
                end
                stutterLoading = false
            end )
        elseif IsValid( stutterSound ) then
            if JOC.PauseMenuOpen then
                stutterSound:Pause()
            else
                stutterSound:SetPos( uiPos )
                stutterSound:Play() -- Use Play() to resume in GMod
            end
        end
    else
        if stutterSound then
            stutterSound:Stop()
            stutterSound = nil
        end
    end

    -- 4. Distance-based Auto-Exit
    local dist = ply:GetPos():Distance( uiPos )
    if dist > interactDist + 20 and isFocused then
        -- Save state on auto-exit
        local data = camData[currentView]
        if data then
            data.pitch = targetCamPitch
            data.yaw = targetCamYaw
            data.zoom = targetZoom
        end

        isFocused = false
        ply:SetEyeAngles( originalAngles )
    end

    -- 5. Lerping and Visual Effects
    local target = isFocused and 1 or 0
    focusLerp = Lerp( RealFrameTime() * 8, focusLerp, target )

    -- Static Fade Logic (Visuals Only)
    local sData = camStaticData[currentView]
    if sData and sData.lockTime > CurTime() then
        staticFade = 15
    else
        staticFade = Lerp( RealFrameTime() * 8, staticFade, 1 )
    end

    -- Decay Flash
    if flashAlpha > 0 then
        flashAlpha = math.max( 0, flashAlpha - RealFrameTime() * 1000 )
    end

    JOC.Cameras.IsFocused = isFocused

    -- 6. Smoothing & Cursor Logic
    if not isFocused then
        targetCamPitch = 0
        targetCamYaw = 0
        targetZoom = 0
        camOffsetPitch = Lerp( RealFrameTime() * 5, camOffsetPitch, 0 )
        camOffsetYaw = Lerp( RealFrameTime() * 5, camOffsetYaw, 0 )
        camZoom = Lerp( RealFrameTime() * 5, camZoom, 0 )
        if isCursorActive then isCursorActive = false end
        cursorX, cursorY = 0, 0
    else
        camOffsetPitch = Lerp( RealFrameTime() * 10, camOffsetPitch, targetCamPitch )
        camOffsetYaw = Lerp( RealFrameTime() * 10, camOffsetYaw, targetCamYaw )
        camZoom = Lerp( RealFrameTime() * 8, camZoom, targetZoom )
        
        -- 7. Bonnie Detection Logic
        local camD = camData[currentView]
        if camD and (brokenCameras[currentView] or 0) < CurTime() then
            local dynamicAng = camD.ang + Angle( camOffsetPitch, camOffsetYaw, 0 )
            local camPos = camD.pos
            local camForward = dynamicAng:Forward()
            
            -- Find Bonnie entities in the world
            local bonnies = ents.FindByClass("npc_drg_ignited_bonnie")
            for _, bEnt in ipairs(bonnies) do
                if IsValid(bEnt) then
                    -- Is Bonnie close enough to the camera to be "at the door"?
                    if bEnt:GetPos():DistToSqr(camPos) < 400 * 400 then
                        -- Detect Head Position
                        -- Detect Face/Eye Position for maximum precision
                        local headPos = bEnt:GetPos() + Vector(0,0,65)
                        
                        -- Prioritize Attachments (Eyes) over Bones
                        local eyeL = bEnt:LookupAttachment("eye_l")
                        local eyeR = bEnt:LookupAttachment("eye_r")
                        local attachment = eyeL ~= 0 and eyeL or (eyeR ~= 0 and eyeR or nil)
                        
                        if attachment then
                            local attData = bEnt:GetAttachment(attachment)
                            if attData then headPos = attData.Pos end
                        else
                            -- Fallback to Bones
                            local boneNames = {"bonnie head", "ValveBiped.Bip01_Head1", "Head", "Bip01_Head1", "joint_head"}
                            for _, name in ipairs(boneNames) do
                                local bID = bEnt:LookupBone(name)
                                if bID then
                                    local bp, _ = bEnt:GetBonePosition(bID)
                                    if bp then headPos = bp break end
                                end
                            end
                        end
                        
                        -- Raycast/Visibility Check
                        local dirToHead = (headPos - camPos):GetNormalized()
                        local dot = camForward:Dot(dirToHead)
                        
                        -- Wider detection cone for easier face reaction: 0.93 (~21 degrees)
                        if dot > 0.93 and not bEnt._JOC_LookedAt then
                            local tr = util.TraceLine({
                                start = camPos,
                                endpos = headPos,
                                filter = {bEnt, LocalPlayer()},
                                mask = MASK_SOLID_BRUSHONLY
                            })
                            
                            if not tr.Hit then -- Line of Sight is Clear
                                print("[JOC] Detection Triggered! Bonnie is attacking...")
                                bEnt._JOC_LookedAt = true -- Local debounce
                                
                                net.Start("JOC_Bonnie_LookedAt")
                                net.SendToServer()
                            end
                        end
                    end
                end
            end
            
            -- 8. Foxy Detection Logic (High Precision Head Stare)
            local foxes = ents.FindByClass("npc_drg_ignited_foxy")
            local isLookingAtFoxy = false
            for _, fEnt in ipairs(foxes) do
                if IsValid(fEnt) then
                    foxyEntAttached = fEnt -- For local visuals
                    
                    if fEnt:GetPos():DistToSqr(camPos) < 600 * 600 then
                        -- Detect Face/Eye Position for maximum precision
                        local headPos = fEnt:GetPos() + Vector(0,0,65)
                        
                        -- Prioritize Attachments (Eyes) over Bones
                        local eyeL = fEnt:LookupAttachment("eye_l")
                        local eyeR = fEnt:LookupAttachment("eye_r")
                        local attachment = eyeL ~= 0 and eyeL or (eyeR ~= 0 and eyeR or nil)
                        
                        if attachment then
                            local attData = fEnt:GetAttachment(attachment)
                            if attData then headPos = attData.Pos end
                        else
                            -- Fallback to Bones
                            local boneNames = {"ValveBiped.Bip01_Head1", "Head", "Bip01_Head1", "joint_head"}
                            for _, name in ipairs(boneNames) do
                                local bID = fEnt:LookupBone(name)
                                if bID then
                                    local bp, _ = fEnt:GetBonePosition(bID)
                                    if bp then headPos = bp break end
                                end
                            end
                        end
                        
                        local dirToHead = (headPos - camPos):GetNormalized()
                        local dot = camForward:Dot(dirToHead)
                        
                        -- Wider detection cone for easier face reaction: 0.93 (~21 degrees)
                        if dot > 0.93 then
                            local traceStart = camPos + dirToHead * 10
                            local tr = util.TraceLine({
                                start = traceStart,
                                endpos = headPos,
                                filter = function(ent) 
                                    if ent == fEnt or ent:IsPlayer() then return false end
                                    return true 
                                end,
                                mask = MASK_SHOT
                            })
                            
                            if not tr.Hit or tr.Entity == fEnt then
                                isLookingAtFoxy = true
                                break
                            end
                        end
                    end
                end
            end
            
            -- Stare Timer & Net Message
            if isLookingAtFoxy then
                foxyStareTime = foxyStareTime + RealFrameTime()
                
                -- Visual Cue: Red eyes logic removed per user request

                if foxyStareTime >= 3 and IsValid(foxyEntAttached) and not foxyEntAttached._JOC_StaredOnce then
                    foxyEntAttached._JOC_StaredOnce = true
                    net.Start("JOC_Foxy_LookedAt")
                    net.SendToServer()
                    print("[JOC] Foxy Stared Down! Sending Retreat signal.")
                end
            else
                if foxyStareTime > 0 then
                    -- Reset eyes to white if we look away early
                -- Eye reset removed
                end
                foxyStareTime = math.max(0, foxyStareTime - RealFrameTime() * 2)
            end
            
            -- Eye Color Sync (Removed)
            if IsValid(foxyEntAttached) then
                -- 9. Foxy Stare Shake (Visual Jitter)
                if foxyStareTime > 1.0 then -- Start later for subtlety
                    local progress = math.Clamp(foxyStareTime / 3, 0, 1)
                    local shakeIntensity = math.pow(progress, 3) * 0.7 
                    local jitter = Vector(
                        math.Rand(-1, 1) * shakeIntensity,
                        math.Rand(-1, 1) * shakeIntensity,
                        math.Rand(-1, 1) * shakeIntensity
                    )
                    -- Use a local cache or Ensure GetPos is stationary
                    foxyEntAttached:SetRenderOrigin(foxyEntAttached:GetPos() + jitter)
                else
                    foxyEntAttached:SetRenderOrigin() -- Reset to default
                end
            end
        end
    end
end )

hook.Add( "PlayerBindPress", "JOC_CameraInteraction_Bind", function( ply, bind, pressed )
    if bind:find( "+use" ) and pressed then
        -- Exit Focus
        if isFocused then
            -- Save current state before exiting
            local data = camData[currentView]
            if data then
                data.pitch = targetCamPitch
                data.yaw = targetCamYaw
                data.zoom = targetZoom
            end

            isFocused = false
            ply:SetEyeAngles( originalAngles )
            surface.PlaySound( "tjoc/player/tv/SFX_Office_MonitorOff.ogg" )
            
            net.Start("JOC_Camera_RequestExit")
            net.SendToServer()
            
            return true
        end

        -- Request Enter Focus
        if JOC.CamerasDisabled then return end
        
        local dist = ply:GetPos():Distance( uiPos )
        local lookingAt = IsLookingAtUI(ply)
        
        if dist < interactDist and lookingAt then
            net.Start("JOC_Camera_RequestEnter")
            net.SendToServer()
            return true
        end
    end

    -- Zoom Controls while focused
    if isFocused and pressed then
        if bind:find( "invnext" ) then -- Scroll Down
            targetZoom = math.Clamp( targetZoom - 0.1, 0, 1 )
            return true
        elseif bind:find( "invprev" ) then -- Scroll Up
            targetZoom = math.Clamp( targetZoom + 0.1, 0, 1 )
            return true
        end

        -- Cursor Toggle (Right Click)
        if bind:find( "+attack2" ) then
            isCursorActive = not isCursorActive
            return true
        end

        -- Navigation Click (Left Click)
        if isCursorActive and bind:find( "+attack" ) then
            if CurTime() < lastClickTime + 0.3 then return end

            local distLeft = math.sqrt( (cursorX - (navLX + 10))^2 + (cursorY - (navY + 16))^2 )
            local distRight = math.sqrt( (cursorX - (navRX - 10))^2 + (cursorY - (navY + 16))^2 )

            if distLeft < 100 or distRight < 100 then
                lastClickTime = CurTime()

                local oldCam = camData[currentView]
                if oldCam then
                    oldCam.pitch = targetCamPitch
                    oldCam.yaw = targetCamYaw
                    oldCam.zoom = targetZoom
                end

                staticFade = 15
                surface.PlaySound( "tjoc/player/tv/SFX_LR_TV_Switch.ogg" )
                
                if currentView == 0 then
                    if distLeft < 100 then currentView = 1 else currentView = 2 end
                elseif currentView == 1 then
                    if distLeft < 100 then currentView = 2 else currentView = 0 end
                elseif currentView == 2 then
                    if distLeft < 100 then currentView = 0 else currentView = 1 end
                end

                local newCam = camData[currentView]
                if newCam then
                    targetCamPitch = newCam.pitch
                    targetCamYaw = newCam.yaw
                    targetZoom = newCam.zoom
                    camOffsetPitch = targetCamPitch
                    camOffsetYaw = targetCamYaw
                    camZoom = targetZoom
                end

                net.Start("JOC_Camera_UpdateView")
                net.WriteInt(currentView, 4)
                net.SendToServer()

                return true
            end
        end
    end
end )


hook.Add( "CreateMove", "JOC_CameraInteraction_Freeze", function( cmd )
    local ply = LocalPlayer()
    local isUsingDoor = IsValid(ply) and ply:GetNWBool("JOC_IsUsingDoor")

    if isFocused or isUsingDoor then
        cmd:SetForwardMove( 0 )
        cmd:SetSideMove( 0 )
        cmd:SetButtons( bit.band( cmd:GetButtons(), bit.bnot( IN_JUMP + IN_DUCK ) ) )

        if isUsingDoor then
            -- Authoritative lock to prevent mouse jitter
            cmd:SetMouseX( 0 )
            cmd:SetMouseY( 0 )

            if ply:GetNWBool("JOC_IsGliding") then
                local targetVecAng = ply:GetNWVector("JOC_GlideAng")
                cmd:SetViewAngles( Angle(targetVecAng.x, targetVecAng.y, targetVecAng.z) )
            else
                -- If glide finished but still locked (waiting for door to close), lock to current frame's angles
                cmd:SetViewAngles( cmd:GetViewAngles() )
            end
            return 
        end

        if not isFocused then return end -- Using door doesn't need mouse logic below

        local rawX = cmd:GetMouseX()
        local rawY = cmd:GetMouseY()
        local sensitivity = GetConVar("sensitivity"):GetFloat()

        if isCursorActive then
            local cursorScale = sensitivity * 0.05
            cursorX = math.Clamp( cursorX + rawX * cursorScale, -resW / 2 + 10, resW / 2 - 10 )
            cursorY = math.Clamp( cursorY + rawY * cursorScale, -resH / 2 + 10, resH / 2 - 10 )
        else
            local panScale = sensitivity * 0.002
            targetCamYaw = math.Clamp( targetCamYaw - rawX * panScale, -45, 45 )
            targetCamPitch = math.Clamp( targetCamPitch + rawY * panScale, -30, 30 )
        end

        cmd:SetViewAngles( cmd:GetViewAngles() )
    end
end )

-- 8. Manage Camera Static Loops (Bonnie & Foxy)
hook.Add("Think", "JOC_CameraStaticSounds_Think", function()
    -- Stop all sounds if cameras are disabled
    if JOC.CamerasDisabled then
        for camID, station in pairs(brokenCamSounds) do
            if IsValid(station) then
                station:Stop()
            end
            brokenCamSounds[camID] = nil
        end
        
        for camID, sData in pairs(camStaticData) do
            if IsValid(sData.loopSound) then
                sData.loopSound:Stop()
                sData.loopSound = nil
            end
        end
        return
    end
    
    -- Handle Bonnie (Broken Cameras)
    for camID, station in pairs(brokenCamSounds) do
        if not IsValid(station) then
            brokenCamSounds[camID] = nil
            continue
        end

        local breakEnd = brokenCameras[camID] or 0
        if CurTime() >= breakEnd then
            station:Stop()
            brokenCamSounds[camID] = nil
            continue
        end

        if JOC.PauseMenuOpen then
            station:Pause()
        else
            station:Play()
            station:SetPos(uiPos)
            local targetVol = (isFocused and currentView == camID) and 1 or 0
            station:SetVolume(Lerp(RealFrameTime() * 15, station:GetVolume(), targetVol))
        end
    end

    -- Handle Foxy (Stun Static)
    for camID, sData in pairs(camStaticData) do
        if sData.type == "Foxy" and sData.lockTime > CurTime() then
            if not IsValid(sData.loopSound) then
                if not sData.loopLoading then
                    sData.loopLoading = true
                    sound.PlayFile("sound/tjoc/player/tv/SFX_TVStatic.ogg", "noplay", function(station, err, errStr)
                        if IsValid(station) then
                            station:EnableLooping(true)
                            station:SetVolume(0) -- Start muted for transition
                            station:Play()
                            sData.loopSound = station
                        end
                        sData.loopLoading = false
                    end)
                end
            else
                if JOC.PauseMenuOpen then
                    sData.loopSound:Pause()
                else
                    sData.loopSound:Play()
                    sData.loopSound:SetPos(uiPos)
                    local targetVol = (isFocused and currentView == camID) and 1 or 0
                    sData.loopSound:SetVolume(Lerp(RealFrameTime() * 15, sData.loopSound:GetVolume(), targetVol))
                end
            end
        elseif IsValid(sData.loopSound) then
            sData.loopSound:Stop()
            sData.loopSound = nil
        end
    end
end)

hook.Add( "CalcView", "JOC_CameraInteraction_View", function( ply, pos, ang, fov )
    -- Never override jumpscare camera POV
    if IsValid(ply) and ply:GetNWBool("JOC_InJumpscare", false) then
        return
    end

    if focusLerp > 0.01 then
        local view = {}
        local targetPos = uiPos + uiAng:Up() * 55 
        local targetAng = (uiPos - targetPos):Angle()
        
        view.origin = LerpVector( focusLerp, pos, targetPos )
        view.angles = LerpAngle( focusLerp, ang, targetAng )
        view.fov = Lerp( focusLerp, fov, 75 ) 
        
        return view
    end
end )

-- Network Receivers
net.Receive("JOC_Camera_Allowed", function()
    local ply = LocalPlayer()
    if not IsValid(ply) then return end
    
    currentView = net.ReadInt(4)
    originalAngles = ply:EyeAngles()
    isFocused = true
    flashAlpha = 255
    surface.PlaySound( "tjoc/player/tv/SFX_LR_TV_On.ogg" )

    -- Restore saved state for the current view
    local data = camData[currentView]
    if data then
        targetCamPitch = data.pitch
        targetCamYaw = data.yaw
        targetZoom = data.zoom
        -- Set offsets immediately to prevent jumping from 0,0
        camOffsetPitch = targetCamPitch
        camOffsetYaw = targetCamYaw
        camZoom = targetZoom
    end
    
    timer.Simple( 0.12, function()
        staticFade = 15
    end )

    timer.Simple( 0.2, function()
        surface.PlaySound( "tjoc/player/tv/SFX_LR_TV_Switch.ogg" )
    end )
end)

net.Receive("JOC_Camera_ForceExit", function()
    if isFocused then
        isFocused = false
        LocalPlayer():SetEyeAngles( originalAngles )
        surface.PlaySound( "tjoc/player/tv/SFX_LR_TV_PauseOff.ogg" )
    end
end)

local staticSounds = {
    "tjoc/ui/SFX_Basement_Monitor_Static_1.ogg",
    "tjoc/ui/SFX_Basement_Monitor_Static_2.ogg",
    "tjoc/ui/SFX_Basement_Monitor_Static_3.ogg",
    "tjoc/ui/SFX_Basement_Monitor_Static_4.ogg",
    "tjoc/ui/SFX_Basement_Monitor_Static_5.ogg",
    "tjoc/ui/SFX_Basement_Monitor_Static_6.ogg",
    "tjoc/ui/SFX_Basement_Monitor_Static_7.ogg",
    "tjoc/ui/SFX_Basement_Monitor_Static_8.ogg"
}

net.Receive("JOC_AI_Movement", function()
    local camID = net.ReadInt(4)
    
    if JOC.CamerasDisabled then return end
    
    if isFocused then
        -- Localized Static Effect (Only if looking at the camera that moved)
        if currentView == camID then
            staticFade = 15
            
            -- Localized Static Sound
            local snd = table.Random(staticSounds)
            sound.Play(snd, uiPos, 75, 100, 1)
        end
    end
end)

net.Receive("JOC_GFreddyLaugh", function()
    local snd = net.ReadString()
    if snd and snd ~= "" then
        surface.PlaySound(snd)
    end
end)

net.Receive("JOC_Static_Effect", function()
    local camID = net.ReadInt(4)
    local duration = net.ReadFloat()
    local sType = net.ReadString() or ""
    
    if JOC.CamerasDisabled then return end
    
    if camStaticData[camID] then
        camStaticData[camID].lockTime = CurTime() + duration
        camStaticData[camID].type = sType
        
        -- Play Glitch once on start for Foxy (Bonnie style)
        if sType == "Foxy" then
            surface.PlaySound("tjoc/player/tv/SFX_TextGlitch.ogg")
        end
        
        print("[JOC] Static Lock (" .. sType .. ") applied to Cam " .. camID .. " for " .. duration .. "s")
    end
end)

net.Receive("JOC_Camera_Disable", function()
    JOC.CamerasDisabled = true
    
    -- Force exit if currently focused
    if isFocused then
        isFocused = false
        LocalPlayer():SetEyeAngles( originalAngles )
        surface.PlaySound("tjoc/player/tv/SFX_LR_TV_PauseOff.ogg")
    end
    
    print("[JOC] Camera system has been disabled (Power Failure)")
end)

net.Receive("JOC_Camera_Enable", function()
    JOC.CamerasDisabled = false
    print("[JOC] Camera system has been enabled.")
end)

