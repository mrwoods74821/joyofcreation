local flashlight = nil
local flashlight_enabled = false

local function ToggleFlashlight(state)
    if state == nil then
        flashlight_enabled = not flashlight_enabled
    else
        flashlight_enabled = state
    end
    
    -- Sound Effect
    LocalPlayer():EmitSound( "tjoc/player/flashlight/FlashOn.ogg", 0, 100, 0.8 )
    
    -- 1. Manage Local Light (For the player's own eyes)
    if flashlight_enabled then
        if not IsValid( flashlight ) then
            flashlight = ProjectedTexture()
            flashlight:SetTexture( "effects/flashlight001" )
            flashlight:SetFarZ( 1024 )
            flashlight:SetFOV( JOC.Config.FlashlightFOV or 70 )
            flashlight:SetBrightness( JOC.Config.FlashlightBrightness or 2.5 )
            flashlight:SetEnableShadows( true )
        end
    else
        if IsValid( flashlight ) then
            flashlight:Remove()
            flashlight = nil
        end
    end
end

-- Expose for door logic
JOC.ToggleFlashlight = ToggleFlashlight

-- Update the local light position
hook.Add( "Think", "JOC_Flashlight_LocalThink", function()
    local ply = LocalPlayer()
    if not IsValid( ply ) or not flashlight_enabled or not IsValid( flashlight ) then return end

    local target_ang = ply:EyeAngles()
    local eye_pos = ply:EyePos()
    
    flashlight:SetPos( eye_pos + target_ang:Forward() * 10 )
    flashlight:SetAngles( target_ang )
    flashlight:Update()
end )

-- Cleanup logic
hook.Add( "PlayerDeath", "JOC_Flashlight_LocalCleanup", function( victim )
    if victim == LocalPlayer() and IsValid( flashlight ) then
        flashlight:Remove()
        flashlight = nil
        flashlight_enabled = false
    end
end )
