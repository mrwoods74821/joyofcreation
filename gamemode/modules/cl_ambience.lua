JOC = JOC or {}

local ambienceSound
local currentSFX
local noiseStations = {}

local sfxList = {
    "tjoc/ambient/sfx/SFX_BR_Random_1.ogg",
    "tjoc/ambient/sfx/SFX_BR_Random_2.ogg",
    "tjoc/ambient/sfx/SFX_BR_Random_3.ogg",
    "tjoc/ambient/sfx/SFX_BR_Random_4.ogg",
    "tjoc/ambient/sfx/SFX_Basement_05.ogg",
    "tjoc/ambient/sfx/SFX_LR_Random_1.ogg",
    "tjoc/ambient/sfx/SFX_LR_Random_2.ogg",
    "tjoc/ambient/sfx/SFX_LR_Random_3.ogg",
    "tjoc/ambient/sfx/SFX_LR_Random_4.ogg",
    "tjoc/ambient/sfx/SFX_LR_Random_5.ogg",
    "tjoc/ambient/sfx/SFX_LR_Random_6.ogg",
    "tjoc/ambient/sfx/SFX_Office_Spook_AnimatronicSong.ogg",
    "tjoc/ambient/sfx/SFX_Office_Spook_MusicBox.ogg",
    "tjoc/ambient/sfx/SFX_Office_Spook_Weird_1.ogg",
    "tjoc/ambient/sfx/SFX_Office_Spook_Weird_2.ogg",
    "tjoc/ambient/sfx/SFX_Office_Spook_Weird_3.ogg",
    "tjoc/ambient/sfx/SFX_Office_Spook_Weird_4.ogg",
    "tjoc/ambient/sfx/SFX_Office_Spook_Weird_5.ogg",
    "tjoc/ambient/sfx/SFX_Office_Spook_Weird_6.ogg",
    "tjoc/ambient/sfx/SFX_Office_Spook_Weird_7.ogg",
    "tjoc/ambient/sfx/chicacreek.wav",
    "tjoc/ambient/sfx/creepy_siren.wav",
    "tjoc/ambient/sfx/foxy scrape.wav",
    "tjoc/ambient/sfx/luliby1.wav",
    "tjoc/ambient/sfx/luliby2.wav",
    "tjoc/ambient/sfx/reversedmusicbox4.mp3",
    "tjoc/ambient/sfx/thunder.wav",
    "tjoc/ambient/sfx/sfx_laugh1.ogg",
    "tjoc/ambient/sfx/sfx_laugh2.ogg",
    "tjoc/ambient/sfx/sfx_laugh3.ogg",
    "tjoc/ambient/sfx/sfx_verblaugh.wav",
    "tjoc/ambient/sfx/sfx_verblaugh_2.wav",
    "tjoc/ambient/sfx/sfx_verblaugh_3.wav",
    "tjoc/ambient/sfx/sfx_verblaugh_4.wav",
    "tjoc/ambient/sfx/sfx_verblaugh_5.wav"
}

local noiseList = {
    "sound/tjoc/ambient/noise/SFX_CeilingFan.ogg",
    "sound/tjoc/ambient/noise/SFX_Office_Clock.ogg",
    "sound/tjoc/ambient/noise/SFX_Office_WindHowl2_Loop.ogg",
    "sound/tjoc/ambient/noise/SFX_Office_WindHowl_Loop.ogg",
    "sound/tjoc/ambient/noise/SFX_ThunderAMB.ogg"
}

function JOC.StartAmbience()
    if JOC.AmbienceLoading then return end

    -- Main Ambience Loop
    if not IsValid( ambienceSound ) then
        JOC.AmbienceLoading = true
        sound.PlayFile( "sound/tjoc/ambient/ambience1.mp3", "noplay", function( station, errId, errName )
            JOC.AmbienceLoading = false
            if IsValid( station ) then
                ambienceSound = station
                ambienceSound:EnableLooping( true )
                ambienceSound:SetVolume( JOC.Config.AmbienceVolume or 0.15 )
                
                ambienceSound:Play()
                if JOC.PauseMenuOpen then
                    ambienceSound:Pause()
                end
            end
        end )
    else
        ambienceSound:Play()
    end

    -- Background Noises (Looped simultaneously)
    for _, noisePath in ipairs( noiseList ) do
        if not IsValid( noiseStations[noisePath] ) then
            sound.PlayFile( noisePath, "noplay", function( station, errId, errName )
                if IsValid( station ) then
                    noiseStations[noisePath] = station
                    station:EnableLooping( true )
                    station:SetVolume( (JOC.Config.AmbienceVolume or 0.15) * (JOC.Config.NoiseVolume or 0.5) )
                    
                    station:Play()
                    if JOC.PauseMenuOpen then
                        station:Pause()
                    end
                end
            end )
        else
            noiseStations[noisePath]:Play()
        end
    end

    JOC.ScheduleNextSFX()
end

function JOC.StopAmbience()
    if ambienceSound then ambienceSound:Stop() end
    
    if currentSFX then 
        currentSFX:Stop() 
        currentSFX = nil
    end

    for _, station in pairs( noiseStations ) do
        if IsValid( station ) then station:Stop() end
    end

    timer.Remove( "JOC_RandomSFXTimer" )
end

function JOC.PauseAmbience()
    if ambienceSound then ambienceSound:Pause() end
    if currentSFX then currentSFX:Stop() end -- CSoundPatch stop = pause
    for _, station in pairs( noiseStations ) do
        if IsValid( station ) then station:Pause() end
    end
    timer.Pause( "JOC_RandomSFXTimer" )
end

function JOC.ResumeAmbience()
    if ambienceSound then ambienceSound:Play() end
    if currentSFX then currentSFX:Play() end
    for _, station in pairs( noiseStations ) do
        if IsValid( station ) then station:Play() end
    end
    timer.UnPause( "JOC_RandomSFXTimer" )
end

function JOC.PlayRandomSFX()
    if currentSFX and currentSFX:IsPlaying() then
        JOC.ScheduleNextSFX()
        return 
    end

    -- Clean up old SFX before playing new one
    if currentSFX then
        currentSFX:Stop()
        currentSFX = nil
    end

    local randomSFXName = table.Random( sfxList )
    currentSFX = CreateSound( LocalPlayer(), randomSFXName )
    
    if currentSFX then
        currentSFX:PlayEx( JOC.Config.SFXVolume or 0.5, 100 )
        currentSFX:SetDSP( 15 ) -- Apply subtle muffle effect
        JOC.ScheduleNextSFX()
    end
end

function JOC.ScheduleNextSFX()
    local min = JOC.Config.SFXMinInterval or 10
    local max = JOC.Config.SFXMaxInterval or 120
    local delay = math.random( min, max )
    
    timer.Create( "JOC_RandomSFXTimer", delay, 1, function()
        JOC.PlayRandomSFX()
    end )
end

hook.Add( "Think", "JOC_AmbienceAutoStart", function()
    -- More robust check: Start if we are logically in-game and not at menu
    if not JOC.MainMenuOpen and not JOC.AmbienceStarted then
        -- Check if fade-in has happened or is happening
        if JOC.GameFadeInStartTime then
            JOC.AmbienceStarted = true
            JOC.StartAmbience()
        end
    end
end )

-- Dynamic Ambience & Progression
local ambienceTracks = {
    [1] = "sound/tjoc/ambient/ambience1.mp3",
    [2] = "sound/tjoc/ambient/ambience2.ogg",
    [3] = "sound/tjoc/ambient/ambience3.mp3",
    [4] = "sound/tjoc/ambient/ambience4.mp3",
    [5] = "sound/tjoc/ambient/ambience_powerout.mp3"
}

function JOC.SetAmbienceTrack( index )
    local path = ambienceTracks[index]
    if not path then return end
    
    print("[JOC] Client: Switching Ambience to Track " .. index)
    
    -- Special Case: Power Out (Index 5)
    -- Stop all background noises (Fan, Clock, etc.)
    if index == 5 then
        for k, station in pairs( noiseStations ) do
            if IsValid( station ) then 
                station:Stop() 
                noiseStations[k] = nil
            end
        end
    end
    
    -- Fade out current track
    local oldStation = ambienceSound
    if IsValid( oldStation ) then
        local vol = oldStation:GetVolume()
        local steps = 20
        local interval = 0.05
        
        timer.Create( "JOC_AmbienceFadeOut", interval, steps, function()
            if IsValid( oldStation ) then
                local remaining = timer.RepsLeft( "JOC_AmbienceFadeOut" )
                oldStation:SetVolume( (remaining / steps) * vol )
                if remaining == 0 then
                    oldStation:Stop()
                end
            end
        end )
    end
    
    -- Load and fade in new track
    sound.PlayFile( path, "noplay", function( station, errId, errName )
        if IsValid( station ) then
            ambienceSound = station
            ambienceSound:EnableLooping( true )
            ambienceSound:SetVolume( 0 )
            ambienceSound:Play()
            
            local targetVol = JOC.Config.AmbienceVolume or 0.15
            local steps = 20
            local interval = 0.05
            
            timer.Create( "JOC_AmbienceFadeIn", interval, steps, function()
                if IsValid( station ) then
                    local remaining = timer.RepsLeft( "JOC_AmbienceFadeIn" )
                    local progress = 1 - (remaining / steps)
                    station:SetVolume( progress * targetVol )
                end
            end )
        end
    end )
end

net.Receive( "JOC_AmbienceChange", function()
    local index = net.ReadInt( 4 )
    JOC.SetAmbienceTrack( index )
end )

net.Receive( "JOC_GFreddyLaugh", function()
    local sndPath = net.ReadString()
    print("[JOC] Golden Freddy Laugh: " .. sndPath)
    -- Play 2D for all players
    surface.PlaySound( sndPath )
end )
