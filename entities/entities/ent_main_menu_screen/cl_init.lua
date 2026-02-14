include( "shared.lua" )

local width = 400
local height = 300
local scale = 0.05

function ENT:Draw()
    self:DrawModel()

    local pos = self:GetPos() + self:GetUp() * 10 + self:GetForward() * 6.8 + self:GetRight() * -10.5
    local ang = self:GetAngles()
    ang:RotateAroundAxis( ang:Up(), 90 )
    ang:RotateAroundAxis( ang:Forward(), 90 )

    cam.Start3D2D( pos, ang, scale )
        -- Background
        surface.SetDrawColor( 20, 20, 20, 255 )
        surface.DrawRect( 0, 0, width, height )

        -- Title
        draw.SimpleText( "Joy of Creation", "DermaLarge", width / 2, 40, Color( 255, 255, 255 ), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP )

        -- Buttons
        local buttons = {
            { text = "PLAY", action = function() RunConsoleCommand( "joc_start_game" ) end },
            { text = "SETTINGS", action = function() RunConsoleCommand( "joc_open_settings" ) end },
            { text = "EXTRAS", action = function() RunConsoleCommand( "joc_open_extras" ) end, check = function() return cookie.GetNumber( "joc_completed", 0 ) == 1 end },
            { text = "DISCONNECT", action = function() RunConsoleCommand( "disconnect" ) end }
        }

        local mouseX, mouseY = self:GetCursorPos( pos, ang, scale )
        local startY = 100
        
        for i, btn in ipairs( buttons ) do
            local y = startY + (i-1) * 50
            local isHovered = mouseX > 50 and mouseX < width - 50 and mouseY > y and mouseY < y + 40
            local color = isHovered and Color( 255, 0, 0 ) or Color( 255, 255, 255 )
            
            if btn.check and not btn.check() then
                color = Color( 100, 100, 100 )
            end

            draw.SimpleText( btn.text, "DermaDefault", width / 2, y, color, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP )
            
            -- Interaction
            if isHovered and self:GetUsePressed() then
                if btn.check and not btn.check() then
                    surface.PlaySound( "buttons/button10.wav" ) -- Error sound
                else
                    surface.PlaySound( "buttons/button14.wav" )
                    if btn.action then btn.action() end
                end
            end
        end
        
        -- Cursor
        if mouseX and mouseY then
            surface.SetDrawColor( 255, 0, 0, 255 )
            surface.DrawRect( mouseX - 2, mouseY - 2, 4, 4 )
        end

    cam.End3D2D()
end

function ENT:GetCursorPos( pos, ang, scale )
    local ply = LocalPlayer()
    local trace = ply:GetEyeTrace()
    
    if not IsValid( trace.Entity ) or trace.Entity ~= self then return nil, nil end
    
    local cursorWorldPos = trace.HitPos
    local relPos = WorldToLocal( cursorWorldPos, Angle(0,0,0), pos, ang )
    
    local x = relPos.x / scale
    local y = -relPos.y / scale
    
    return x, y
end

function ENT:GetUsePressed()
    local ply = LocalPlayer()
    if ply:KeyPressed( IN_USE ) then
        return true
    end
    return false
end
