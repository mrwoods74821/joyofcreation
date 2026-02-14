local curOffX, curOffY = 0, 0
local function GetMouseParallax(intensityPos, intensityAng)
    local x, y = gui.MousePos()
    local w, h = ScrW(), ScrH()
    
    -- Normalize mouse position to -1 to 1 range
    local tarOffX = (x / w - 0.5) * 2
    local tarOffY = (y / h - 0.5) * 2
    
    -- Smooth the offsets
    local smoothSpeed = 5
    curOffX = Lerp( RealFrameTime() * smoothSpeed, curOffX, tarOffX )
    curOffY = Lerp( RealFrameTime() * smoothSpeed, curOffY, tarOffY )
    
    return curOffX * intensityPos, curOffY * intensityPos, curOffX * intensityAng, curOffY * intensityAng
end

function GM:CalcView( ply, pos, angles, fov )
    if JOC.MainMenuOpen or JOC.CreditsOpen then
        local view = {}
        
        -- Apply Parallax
        local offPX, offPY, offAX, offAY = GetMouseParallax(2, 1) -- Intensity for Pos and Ang
        
        view.origin = JOC.Config.ViewMenuPos + JOC.Config.ViewMenuAng:Right() * offPX + JOC.Config.ViewMenuAng:Up() * -offPY
        view.angles = JOC.Config.ViewMenuAng + Angle(offAY, -offAX, 0)
        view.fov = 90 -- Set fixed FOV
        view.drawviewer = true
        return view
    end
end
