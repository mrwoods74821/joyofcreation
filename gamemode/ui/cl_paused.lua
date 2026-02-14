JOC = JOC or {}

JOC.PauseMenuOpen = false
local pauseMusic = nil

local pauseAng = Angle( 0, 0, 0 )

-- Block Movement and Look around while paused
hook.Add( "CreateMove", "JOC_PauseMenu_BlockMovement", function( cmd )
    if JOC.PauseMenuOpen then
        cmd:ClearButtons()
        cmd:ClearMovement()
        cmd:SetMouseX( 0 )
        cmd:SetMouseY( 0 )
    end
end )

-- Freeze View while paused
hook.Add( "CalcView", "JOC_PauseMenu_FreezeView", function( ply, pos, ang, fov )
    if JOC.PauseMenuOpen then
        local view = {}
        view.origin = pos
        view.angles = pauseAng
        view.fov = fov
        view.drawviewer = false
        return view
    end
end )

-- Font Creation
surface.CreateFont( "JOC_PauseHeader", {
    font = "Inter",
    size = 72,
    weight = 800,
    antialias = true,
} )

surface.CreateFont( "JOC_PauseBtn", {
    font = "Inter",
    size = 36,
    weight = 500,
    antialias = true,
} )

local function PlayPauseMusic()
    if pauseMusic then 
        pauseMusic:SetVolume( 0.5 )
        pauseMusic:Play()
        JOC.PauseMusicFadeStartTime = nil
        return 
    end
    sound.PlayFile( "sound/tjoc/pause_music.mp3", "noplay loop", function( station, errId, errName )
        if IsValid( station ) then
            if JOC.PauseMenuOpen then -- Check if still open
                station:EnableLooping( true )
                station:Play()
                pauseMusic = station
            else
                station:Stop()
                pauseMusic = nil
            end
        else
            print( "JOC Pause Music Error: ", errId, errName )
        end
    end )
end

local function StopPauseMusic()
    if pauseMusic then
        JOC.PauseMusicFadeStartTime = CurTime()
    end
end

hook.Add( "Think", "JOC_PauseMusic_Fade", function()
    if JOC.PauseMusicFadeStartTime and pauseMusic then
        local elapsed = CurTime() - JOC.PauseMusicFadeStartTime
        local duration = 1 -- 1 second fade out
        local vol = math.Clamp( 0.5 - (elapsed / duration * 0.5), 0, 0.5 )
        
        pauseMusic:SetVolume( vol )
        
        if vol <= 0 then
            pauseMusic:Stop()
            pauseMusic = nil
            JOC.PauseMusicFadeStartTime = nil
        end
    end
end )

function JOC.PauseAllSounds()
    if JOC.PauseAmbience then JOC.PauseAmbience() end
    if JOC.PausePhone then JOC.PausePhone() end
    if JOC.PauseCameraSounds then JOC.PauseCameraSounds() end
end

function JOC.ResumeAllSounds()
    if JOC.ResumeAmbience then JOC.ResumeAmbience() end
    if JOC.ResumePhone then JOC.ResumePhone() end
    if JOC.ResumeCameraSounds then JOC.ResumeCameraSounds() end
end

local function TogglePause( state )
    JOC.PauseMenuOpen = state
    gui.EnableScreenClicker( state )
    
    if state then
        pauseAng = LocalPlayer():EyeAngles()
        PlayPauseMusic()
        JOC.PauseAllSounds()
    else
        StopPauseMusic()
        JOC.ResumeAllSounds()
    end
end

-- Robust clicker management
hook.Add( "Think", "JOC_PauseMenu_CursorLock", function()
    if JOC.PauseMenuOpen then
        gui.EnableScreenClicker( true )
    end
end )

-- Override GMod Escape Menu
-- BindPress is the primary way to block flashes
hook.Add( "PlayerBindPress", "JOC_PauseMenu_Override", function( ply, bind, pressed )
    if bind:lower():find( "cancelselect" ) and pressed then
        local mode = GAMEMODE or GM
        if not mode then return end
        
        -- If main menu is open, ESC does nothing (blocks GMod menu)
        if JOC.MainMenuOpen then
            return true -- Block engine menu
        end

        -- Toggle our pause menu and block engine menu
        TogglePause( not JOC.PauseMenuOpen )
        return true
    end
end )

-- PreRender safety net to catch any slips (hides them immediately)
hook.Add( "PreRender", "JOC_PauseMenu_Safety", function()
    if gui.IsGameUIVisible() then
        local mode = GAMEMODE or GM
        if not mode then return end

        gui.HideGameUI()
        
        if not JOC.MainMenuOpen and not JOC.PauseMenuOpen then
            TogglePause( true )
        end
    end
end )

-- Sound Suppression while paused
hook.Add( "EntityEmitSound", "JOC_PauseMenu_Silence", function( data )
    if JOC.PauseMenuOpen then
        -- Allow our pause music, block everything else
        -- Check if its the pause music file strictly
        local snd = data.OriginalSoundName:lower()
        if snd:find( "pause_music" ) then
            return true
        end
        return false -- BLOCK EVERYTHING ELSE
    end
end )

-- Drawing Logic
hook.Add( "HUDPaint", "JOC_PauseMenu_Draw", function()
    if not JOC.PauseMenuOpen then return end
    
    local w, h = ScrW(), ScrH()
    local time = CurTime()
    
    -- 1. Animated Static Background (Full Screen)
    surface.SetDrawColor( 0, 0, 0, 220 )
    surface.DrawRect( 0, 0, w, h )
    
    -- Layer 1: Moving "Noise Blocks"
    for i = 1, 20 do
        local bw = math.random( 100, 400 )
        local bh = math.random( 1, 4 )
        local bx = math.random( 0, w - bw )
        local by = math.random( 0, h - bh )
        local alpha = math.random( 5, 20 )
        surface.SetDrawColor( 255, 255, 255, alpha )
        surface.DrawRect( bx, by, bw, bh )
    end
    
    -- Layer 2: Rapid Flickering Grain
    surface.SetDrawColor( 255, 255, 255, 10 )
    for i = 1, 1000 do
        local x = math.random( 0, w )
        local y = math.random( 0, h )
        surface.DrawRect( x, y, 1, 1 )
    end

    -- Layer 3: Scanned Lines (moving down)
    local scanY = ( time * 100 ) % h
    surface.SetDrawColor( 255, 255, 255, 15 )
    surface.DrawRect( 0, scanY, w, 2 )

    -- 2. Header
    local headerText = game.SinglePlayer() and "PAUSED" or "MENU"
    -- Header text white as requested
    draw.SimpleText( headerText, "JOC_PauseHeader", w / 2, h * 0.2, Color( 255, 255, 255, 255 ), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER )

    -- 3. Buttons
    local btns = {
        { text = "CONTINUE", func = function() TogglePause( false ) end },
        { text = "OPTIONS", func = function() end },
        { text = "DISCONNECT", func = function() RunConsoleCommand( "disconnect" ) end }
    }

    local startY = h * 0.45
    local spacing = 80 -- Increased spacing for better menu feel
    local mx, my = gui.MousePos()

    for k, btn in ipairs( btns ) do
        local bx = w / 2
        local by = startY + (k-1) * spacing
        
        surface.SetFont( "JOC_PauseBtn" )
        local tw, th = surface.GetTextSize( btn.text )
        local isHovered = ( mx > bx - tw / 2 and mx < bx + tw / 2 and my > by - th / 2 and my < by + th / 2 )
        
        -- Subtle "twitch" or scale on hover? Just color for now as per image
        local col = isHovered and Color( 255, 255, 255, 255 ) or Color( 100, 100, 100, 200 )
        
        -- Draw button shadow for better readability against static
        draw.SimpleText( btn.text, "JOC_PauseBtn", bx + 2, by + 2, Color( 0, 0, 0, 200 ), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER )
        draw.SimpleText( btn.text, "JOC_PauseBtn", bx, by, col, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER )
        
        if isHovered and input.IsMouseDown( MOUSE_LEFT ) then
            if not btn.clicked then
                btn.clicked = true
                -- No sound as requested
                btn.func()
            end
        else
            btn.clicked = false
        end
    end
end )
