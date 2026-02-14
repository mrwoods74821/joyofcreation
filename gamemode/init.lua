-- Includes
AddCSLuaFile( "cl_init.lua" )
AddCSLuaFile( "shared.lua" )
AddCSLuaFile( "config/sh_config.lua" )
include( "config/sh_config.lua" )
include( "shared.lua" )

-- Client-side Core & UI setup for downloading
AddCSLuaFile( "core/cl_view.lua" )
AddCSLuaFile( "core/cl_music.lua" )
AddCSLuaFile( "core/cl_camera.lua" )
AddCSLuaFile( "ui/cl_menu.lua" )
AddCSLuaFile( "ui/cl_paused.lua" )
AddCSLuaFile( "ui/cl_credits.lua" )
AddCSLuaFile( "modules/cl_viewbob.lua" )
AddCSLuaFile( "modules/sh_footsteps.lua" )
AddCSLuaFile( "modules/cl_ambience.lua" )
AddCSLuaFile( "modules/cl_flashlight.lua" )
AddCSLuaFile( "modules/sh_doors.lua" )
AddCSLuaFile( "modules/sh_phone.lua" )
AddCSLuaFile( "modules/sh_playeranims.lua" )
AddCSLuaFile( "modules/cl_npc_sprite_occlusion.lua" )
include( "modules/sv_flashlight.lua" )

-- Server-side Core
include( "core/sv_player.lua" )
include( "core/sv_gamestate.lua" )
include( "core/sv_npc_manager.lua" )
include( "core/sv_camera.lua" )
include( "modules/sh_doors.lua" )
include( "modules/sh_phone.lua" )
include( "modules/sh_playeranims.lua" )

-- AI
include( "core/ai/sv_ai_freddy.lua" )
include( "core/ai/sv_ai_bonnie.lua" )
include( "core/ai/sv_ai_foxy.lua" )


function GM:PlayerLoadout( ply )
    self.BaseClass.PlayerLoadout( self, ply )
end

function GM:PlayerCanHearPlayersVoice( listener, talker )
	return false
end