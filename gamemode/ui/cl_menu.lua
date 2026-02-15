surface.CreateFont( "JOC_MenuBtn", {
    font = "Inter",
    size = 32,
    weight = 500,
} )

local uiScale = JOC.Config.UIScale
local uiWidth = JOC.Config.UIWidth
local uiHeight = JOC.Config.UIHeight

local mainBtns = {
    { text = "SINGLEPLAYER", func = function() 
        RunConsoleCommand( "joc_play" )
        local mode = GAMEMODE or GM
        JOC.MainMenuOpen = false
        gui.EnableScreenClicker( false )
        JOC.GameFadeInStartTime = CurTime()
    end },
    { text = "MULTIPLAYER", func = function() end },
}

local subBtns = {
    { text = "SETTINGS", func = function() end },
    { text = "EXTRAS", func = function() end },
    { text = "CREDITS", func = function() 
        local mode = GAMEMODE or GM
        JOC.MenuFadeStartTime = CurTime()
        JOC.CreditsStartTime = CurTime()
        JOC.CreditsOpen = true
        gui.EnableScreenClicker( false )
    end },
    { text = "DISCONNECT", func = function() RunConsoleCommand( "disconnect" ) end }
}

hook.Add( "PostDrawTranslucentRenderables", "JOC_MenuDraw", function()
    local mode = GAMEMODE or GM
    if not JOC.MainMenuOpen then 
        if gui.IsConsoleVisible() or gui.IsGameUIVisible() then return end
        if not JOC.CreditsOpen and not JOC.PauseMenuOpen then
            gui.EnableScreenClicker( false ) 
        end
        return 
    end

    local alpha = 255
    if JOC.MenuFadeStartTime then
        local elapsed = CurTime() - JOC.MenuFadeStartTime
        alpha = math.Clamp( 255 - (elapsed / JOC.Config.CreditFadeDuration * 255), 0, 255 )
        
        if alpha <= 0 then
            JOC.MainMenuOpen = false
            JOC.MenuFadeStartTime = nil
            gui.EnableScreenClicker( false )
            return
        end
    elseif JOC.MenuFadeInStartTime then
        local elapsed = CurTime() - JOC.MenuFadeInStartTime
        alpha = math.Clamp( (elapsed / 1 * 255), 0, 255 ) -- 1s fade-in
        
        if alpha >= 255 then
            JOC.MenuFadeInStartTime = nil
        end
    end
    local menuPos = JOC.Config.ViewMenuPos
    local menuAng = JOC.Config.ViewMenuAng
    local uiPos = menuPos + menuAng:Forward() * 30 - menuAng:Up() * 10
    local uiAng = Angle( menuAng.p, menuAng.y, menuAng.r )
    uiAng:RotateAroundAxis( uiAng:Forward(), 90 )
    uiAng:RotateAroundAxis( uiAng:Right(), 90 )

    cam.Start3D2D( uiPos, uiAng, uiScale )
        -- Offset to center
        local w, h = uiWidth, uiHeight
        local x = -w / 2
        local y = -h / 2

        -- Title Image
        local titleMat = Material( "tjoc_gamemode/tjoc_title.png", "smooth noclamp" )
        local tw, th = 600, 300
        surface.SetMaterial( titleMat )
        surface.SetDrawColor( 255, 255, 255, alpha )
        surface.DrawTexturedRect( -tw / 2, y - 200, tw, th )

        -- Interaction Logic
        local mX, mY = gui.MousePos()
        local dir = gui.ScreenToVector( mX, mY )
        local start = menuPos
        local normal = uiAng:Up()
        local hitPos = util.IntersectRayWithPlane( start, dir, uiPos, normal )
        
        local cursorX, cursorY = nil, nil
        
        if hitPos then
            local lPos, lAng = WorldToLocal( hitPos, Angle(0,0,0), uiPos, uiAng )
            cursorX = lPos.x / uiScale
            cursorY = -lPos.y / uiScale
        end

        local bh_main = 40
        local bw = 180 -- Slightly wider for "SINGLEPLAYER"

        -- Render Vertical Main Buttons
        local mainStartY = y + 150
        local mainSpacing = 50
        for k, btn in ipairs( mainBtns ) do
            local bx_center = 0
            local by_center = mainStartY + (k-1) * mainSpacing
            
            local bx = bx_center - bw / 2
            local by = by_center - 24 -- Shifted up more
            
            local isHovered = false
            if cursorX and cursorY then
                if cursorX > bx and cursorX < bx + bw and cursorY > by and cursorY < by + bh_main then
                    isHovered = true
                end
            end
            
            local col = isHovered and Color( 255, 255, 255, alpha ) or Color( 100, 100, 100, alpha )
            
            -- Draw button shadow for better readability
            draw.SimpleText( btn.text, "JOC_MenuBtn", bx_center + 1, by_center + 1, Color( 0, 0, 0, alpha * 0.8 ), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER )
            draw.SimpleText( btn.text, "JOC_MenuBtn", bx_center, by_center, col, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER )
            
            if isHovered and input.IsMouseDown( MOUSE_LEFT ) then
                if not btn.clicked then
                    btn.clicked = true
                    btn.func()
                end
            else
                btn.clicked = false
            end
        end

        -- Render Horizontal Sub Buttons
        local subStartY = mainStartY + (#mainBtns * mainSpacing) + 80
        local subGap = 40 -- Constant gap between buttons
        surface.SetFont( "JOC_MenuBtn" )
        
        local totalSubWidth = 0
        local subWidths = {}
        for k, btn in ipairs( subBtns ) do
            local tw, th = surface.GetTextSize( btn.text )
            subWidths[k] = tw
            totalSubWidth = totalSubWidth + tw
        end
        totalSubWidth = totalSubWidth + (subGap * (#subBtns - 1))
        
        local currentX = -totalSubWidth / 2
        for k, btn in ipairs( subBtns ) do
            local bWidth = subWidths[k]
            local bx_center = currentX + bWidth / 2
            local by_center = subStartY
            
            -- Hitbox Logic
            local bx = currentX
            local bw_hit = bWidth
            local bh_hit = 40
            local by_hit = by_center - 24 -- Shifted up more
            
            local isHovered = false
            if cursorX and cursorY then
                if cursorX > bx and cursorX < bx + bw_hit and cursorY > by_hit and cursorY < by_hit + bh_hit then
                    isHovered = true
                end
            end
            
            local col = isHovered and Color( 255, 255, 255, alpha ) or Color( 100, 100, 100, alpha )
            
            -- Draw button shadow for better readability
            draw.SimpleText( btn.text, "JOC_MenuBtn", bx_center + 1, by_center + 1, Color( 0, 0, 0, alpha * 0.8 ), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER )
            draw.SimpleText( btn.text, "JOC_MenuBtn", bx_center, by_center, col, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER )
            
            if isHovered and input.IsMouseDown( MOUSE_LEFT ) then
                if not btn.clicked then
                    btn.clicked = true
                    btn.func()
                end
            else
                btn.clicked = false
            end
            
            currentX = currentX + bWidth + subGap
        end
        
    cam.End3D2D()
    
    if JOC.MainMenuOpen then
        gui.EnableScreenClicker( true )
    end
end )
