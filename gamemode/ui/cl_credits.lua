JOC.CreditsOpen = false
JOC.CreditsStartTime = 0

local uiScale = JOC.Config.UIScale
local uiWidth = JOC.Config.UIWidth
local uiHeight = JOC.Config.UIHeight

local credits = {
    { category = "Created by", names = { "dayflare (Programming)" } },
    { category = "With the help of", names = {
        "Kylet (Mapping)",
        "Bnuymare (Mapping)",
        "shuflelele (Mapping)",
        "Lynch (NextBots)",
        "DogMatter04 (NextBots)",
        "lorelius hogglefart (NextBots)",
        "WYLDKATSFM (NextBots)",
        "Zaurzo (NextBots)",
        "whynotboi (NextBots)",
        "roachisserie chicken (Base)",
        "Dragoteryx (Base)",
        "King David™ (Base)",
        "xdshot (Base)",
        "Nak (Libraries)",
        "TameCoot (Animations)",
        "Evgeny Akabenko (Shaders)",
        "LVutner (Shaders)",
        "ResolutionBlue (Lighting)",
        "cat sniffer (Lighting)",
        "Meetric (Lighting)",
        "Mikey (Lighting)",
        "Riggs Mackay (Lighting)",
        "func_Mathias (Lighting)",
        "The J (Lighting)",
        "Geozek (Assets)",
        "MisterSpringtrap Gaming (Assets)",
        "shortnamesalex (Assets)",
        "Master Oogway (Assets)",
        "Bnuymare (Sounds)",
        "cantwait4theviolence (Sounds)",
        "Those Nights at Rachel's (Sounds)",
        "Riggs Mackay (Helping)",
        "PAC3 (Helping)",
        "FreshmanSound (Trailer Music)",
        "L4je (Inspiration)"
    } },
    { category = "TJOC by", names = {
        "Nick (Nikson)",
        "Phisnom",
        "Licifersam01",
        "Nathan Hanover",
        "MrBreino",
        "Everything_Animations",
        "Superarthurbros",
        "RY-GUY",
        "Ryanthemic",
        "Olivia Steele",
        "John Skaggs",
        "Supersonic2233"
    } }
}

surface.CreateFont( "JOC_CreditsCategory", {
    font = "Inter",
    size = 48,
    weight = 500,
} )

surface.CreateFont( "JOC_CreditsName", {
    font = "Inter",
    size = 32,
    weight = 500,
} )

hook.Add( "PostDrawTranslucentRenderables", "JOC_CreditsDraw", function()
    if not JOC.CreditsOpen then return end

    local menuPos = JOC.Config.ViewMenuPos
    local menuAng = JOC.Config.ViewMenuAng
    local uiPos = menuPos + menuAng:Forward() * 30 - menuAng:Up() * 10
    local uiAng = Angle( menuAng.p, menuAng.y, menuAng.r )
    uiAng:RotateAroundAxis( uiAng:Forward(), 90 )
    uiAng:RotateAroundAxis( uiAng:Right(), 90 )

    cam.Start3D2D( uiPos, uiAng, uiScale )
        local w, h = uiWidth, uiHeight
        local x = -w / 2
        local y = -h / 2

        -- Scroll & Delay Logic
        local delay = JOC.Config.CreditDelay or 0
        local rawElapsed = CurTime() - JOC.CreditsStartTime
        local elapsed = math.max(0, rawElapsed - delay)
        local scrollSpeed = 30
        local fadeInTime = 2

        local alpha = math.Clamp( (rawElapsed / fadeInTime) * 255, 0, 255 )

        -- Layout constants
        local titleMat = Material( "tjoc/tjoc_title.png", "smooth noclamp" )
        local tw, th = 600, 300
        local gapAfterTitle = 50
        local categorySpacing = 60
        local nameSpacing = 40
        local groupSpacing = 50
        local thanksGap = 200

        -- Precompute full credits content height (without THANKS block)
        local contentHeight = th + gapAfterTitle
        for _, group in ipairs( credits ) do
            contentHeight = contentHeight + categorySpacing
            contentHeight = contentHeight + (#group.names * nameSpacing)
            contentHeight = contentHeight + groupSpacing
        end

        local scrollY = uiHeight - (elapsed * scrollSpeed)

        -- Title Image
        surface.SetMaterial( titleMat )
        surface.SetDrawColor( 255, 255, 255, alpha )
        surface.DrawTexturedRect( -tw / 2, scrollY, tw, th )

        local curY = scrollY + th + gapAfterTitle

        for _, group in ipairs( credits ) do
            draw.SimpleText( string.upper(group.category), "JOC_CreditsCategory", 0, curY, Color( 255, 255, 255, alpha ), TEXT_ALIGN_CENTER )
            curY = curY + categorySpacing
            
            for _, name in ipairs( group.names ) do
                draw.SimpleText( name, "JOC_CreditsName", 0, curY, Color( 255, 255, 255, alpha ), TEXT_ALIGN_CENTER )
                curY = curY + nameSpacing
            end
            
            curY = curY + groupSpacing
        end

        -- "THANKS FOR PLAYING" starts only once full credits content has scrolled off-screen
        local creditsTailY = scrollY + contentHeight
        if creditsTailY < -h/2 then
            if not JOC.ThanksStartTime then
                JOC.ThanksStartTime = CurTime()
            end

            local tElapsed = CurTime() - JOC.ThanksStartTime
            local thanksTravelTime = (h / 2) / scrollSpeed
            local thanksHoldTime = 2
            local thanksFadeOutTime = 1.5

            local currentThanksY = math.max(0, h/2 - (tElapsed * scrollSpeed))
            local thanksAlpha = 255

            if tElapsed > thanksTravelTime + thanksHoldTime then
                local fadeElapsed = tElapsed - (thanksTravelTime + thanksHoldTime)
                thanksAlpha = math.Clamp(255 - ((fadeElapsed / thanksFadeOutTime) * 255), 0, 255)

                if thanksAlpha <= 0 then
                    JOC.CreditsFinished = true
                    JOC.CreditsOpen = false
                    JOC.ThanksStartTime = nil
                    JOC.MainMenuOpen = true
                    JOC.MenuFadeInStartTime = CurTime()
                end
            end

            draw.SimpleText( "THANKS FOR PLAYING", "JOC_CreditsCategory", 0, currentThanksY, Color( 255, 255, 255, thanksAlpha ), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER )
        else
            JOC.ThanksStartTime = nil
        end

    cam.End3D2D()
    
    if JOC.CreditsOpen then
        gui.EnableScreenClicker( true )
    end
end )

-- Close credits on Space or Escape
hook.Add( "PlayerButtonDown", "JOC_Credits_Close", function( ply, button )
    if not JOC.CreditsOpen then return end
    if button != KEY_SPACE and button != KEY_ESCAPE then return end
    
    JOC.CreditsOpen = false
    JOC.MainMenuOpen = true
    JOC.MenuFadeInStartTime = CurTime()
    gui.EnableScreenClicker( true )
end )

hook.Add( "PlayerBindPress", "JOC_Credits_Close_Binds", function( ply, bind, pressed )
    if not JOC.CreditsOpen then return end
    if not (bind:find("jump") or bind:find("menu") or bind:find("escape")) then return end
    
    JOC.CreditsOpen = false
    JOC.MainMenuOpen = true
    JOC.MenuFadeInStartTime = CurTime()
    gui.EnableScreenClicker( true )
    return true
end )
