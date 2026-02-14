include( "shared.lua" )
include( "config/sh_config.lua" )

JOC.MainMenuOpen = true

-- Client-side Core
include( "core/cl_view.lua" )
include( "core/cl_music.lua" )
include( "core/cl_camera.lua" )

-- Material Proxies

-- UI
include( "ui/cl_menu.lua" )
include( "ui/cl_paused.lua" )
include( "ui/cl_credits.lua" )
include( "modules/cl_viewbob.lua" )
include( "modules/sh_footsteps.lua" )
include( "modules/cl_ambience.lua" )
include( "modules/cl_flashlight.lua" )
include( "modules/sh_doors.lua" )
include( "modules/sh_phone.lua" )
include( "modules/sh_playeranims.lua" )
include( "modules/cl_npc_sprite_occlusion.lua" )


local vignetteMat = Material( "gui/vignette.png", "smooth noclamp" )

hook.Add( "HUDPaint", "JOC_Vignette", function()
    surface.SetMaterial( vignetteMat )
    surface.SetDrawColor( 0, 0, 0, 230 ) -- Black, more visible
    surface.DrawTexturedRect( 0, 0, ScrW(), ScrH() )
end )

local hudExempt = {
    ["CHudGMod"] = true,
    ["CHudChat"] = true,
    ["CHudWeaponSelection"] = true
}

function GM:HUDShouldDraw( name )
    if hudExempt[name] then return true end
    return false
end

function GM:StartChat( isTeamChat )
    return true -- Disable chat box
end

function GM:ScoreboardShow()
    return false
end

function GM:HUDDrawScoreBoard()
    return false
end

hook.Add( "HUDPaint", "JOC_GameFadeIn", function()
    if not JOC.GameFadeInStartTime then return end

    local elapsed = CurTime() - JOC.GameFadeInStartTime
    local hold = JOC.Config.GameFadeHold or 0.5
    local duration = JOC.Config.GameFadeDuration or 2
    
    local alpha = 255
    if elapsed > hold then
        local fadeElapsed = elapsed - hold
        alpha = math.Clamp( 255 - (fadeElapsed / duration * 255), 0, 255 )
    end

    if alpha > 0 then
        surface.SetDrawColor( 0, 0, 0, math.floor(alpha) )
        surface.DrawRect( 0, 0, ScrW(), ScrH() )
    else
        JOC.GameFadeInStartTime = nil
    end
end )