local footstepCooldowns = {}

local carpetSounds = {
    "tjoc/player/footsteps/SFX_Foostep_Carpet.ogg",
    "tjoc/player/footsteps/SFX_Foostep_Carpet2.ogg",
    "tjoc/player/footsteps/SFX_Foostep_Carpet3.ogg",
    "tjoc/player/footsteps/SFX_Foostep_Carpet4.ogg",
    "tjoc/player/footsteps/SFX_Foostep_Carpet5.ogg",
}

local woodSounds = {
    "tjoc/player/footsteps/SFX_Foostep_Wood.ogg",
    "tjoc/player/footsteps/SFX_Foostep_Wood2.ogg",
    "tjoc/player/footsteps/SFX_Foostep_Wood3.ogg",
    "tjoc/player/footsteps/SFX_Foostep_Wood4.ogg",
    "tjoc/player/footsteps/SFX_Foostep_Wood5.ogg",
}

hook.Add( "PlayerFootstep", "JOC_PlayerFootstep", function( ply, pos, foot, sound, volume, rf )
    local now = CurTime()
    local lastStep = footstepCooldowns[ply] or 0
    local interval = JOC.Config.FootstepInterval or 0.3
    
    if now < lastStep + interval then return true end
    footstepCooldowns[ply] = now
    
    local vol = JOC.Config.FootstepVolume or 0.5
    local pitch = math.random( 95, 105 )
    
    -- Material detection
    local tr = util.TraceLine( {
        start = pos + Vector( 0, 0, 10 ),
        endpos = pos - Vector( 0, 0, 10 ),
        filter = ply
    } )

    local mat = tr.MatType
    local soundSet = carpetSounds -- Default fallback

    if mat == MAT_WOOD then
        soundSet = woodSounds
    elseif mat == MAT_GRASS or mat == MAT_DIRT or mat == MAT_SAND or mat == MAT_FOLIAGE or mat == MAT_SLOSH then
        soundSet = carpetSounds
    end

    local randomSound = table.Random( soundSet )

    -- EmitSound with DSP 15 (Muffled)
    -- This works on both Server and Client and is the most reliable way to network filtered sound
    ply:EmitSound( randomSound, 70, pitch, vol, CHAN_BODY, 0, 15 )
    
    return true -- Suppress default sounds
end )
