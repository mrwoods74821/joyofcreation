local MenuMusic = nil
local CreditsMusic = nil
local MusicLoading = false

hook.Add( "Think", "JOC_MenuMusic", function()
    -- Main Menu Music
    if JOC.MainMenuOpen then
        if not MenuMusic and not MusicLoading then
            MusicLoading = true
            sound.PlayFile( "sound/tjoc/menu_music.mp3", "noplay", function( station, errCode, errStr )
                if IsValid( station ) then
                    station:EnableLooping( true )
                    station:Play()
                    station:SetVolume( JOC.Config.MenuMusicVolume )
                    MenuMusic = station
                else
                    print( "JOC Music Error: ", errStr )
                end
                MusicLoading = false
            end )
        end

        -- Handle Pause
        if MenuMusic then
            if JOC.PauseMenuOpen then
                MenuMusic:Pause()
            else
                MenuMusic:Play()
            end
        end

        -- Handle Fade
        if MenuMusic and JOC.MenuFadeStartTime then
            local elapsed = CurTime() - JOC.MenuFadeStartTime
            local volMultiplier = math.Clamp( 1 - (elapsed / JOC.Config.CreditFadeDuration), 0, 1 )
            MenuMusic:SetVolume( JOC.Config.MenuMusicVolume * volMultiplier )
            
            if volMultiplier <= 0 then
                MenuMusic:Stop()
                MenuMusic = nil
            end
        elseif MenuMusic and JOC.MenuFadeInStartTime then
            local elapsed = CurTime() - JOC.MenuFadeInStartTime
            local volMultiplier = math.Clamp( (elapsed / 1), 0, 1 ) -- 1s fade-in
            
            -- Duck if CreditsMusic is still fading
            local finalVol = JOC.Config.MenuMusicVolume * volMultiplier
            if CreditsMusic and not JOC.CreditsOpen then
                finalVol = finalVol * 0.2
            end
            
            MenuMusic:SetVolume( finalVol )
            
            if volMultiplier >= 1 and not (CreditsMusic and not JOC.CreditsOpen) then
                JOC.MenuFadeInStartTime = nil
            end
        elseif MenuMusic then
            local finalVol = JOC.Config.MenuMusicVolume
            if CreditsMusic and not JOC.CreditsOpen then
                finalVol = finalVol * 0.2
            end
            MenuMusic:SetVolume( finalVol )
        end
    else
        if MenuMusic then
            MenuMusic:Stop()
            MenuMusic = nil
        end
    end

    -- Credits Music
    if JOC.CreditsOpen then
        local delay = JOC.Config.CreditDelay
        local canPlay = CurTime() >= (JOC.CreditsStartTime or 0) + delay

        if canPlay and not CreditsMusic and not MusicLoading then
            MusicLoading = true
            sound.PlayFile( "sound/tjoc/credits_music.mp3", "noplay", function( station, errCode, errStr )
                if IsValid( station ) then
                    station:Play() -- No looping as requested but let it play out
                    station:SetVolume( JOC.Config.MenuMusicVolume )
                    CreditsMusic = station
                else
                    print( "JOC Credits Music Error: ", errStr )
                end
                MusicLoading = false
            end )
        end

        if CreditsMusic then
            if JOC.PauseMenuOpen then
                CreditsMusic:Pause()
            else
                CreditsMusic:Play()
            end
        end
    end

    -- Fade Out Credits Music
    if not JOC.CreditsOpen and CreditsMusic then
        if not JOC.CreditMusicFadeStartTime then
            JOC.CreditMusicFadeStartTime = CurTime()
        end
        
        local elapsed = CurTime() - JOC.CreditMusicFadeStartTime
        local fadeDuration = 3 -- 3 second fade out
        local volMultiplier = math.Clamp( 1 - (elapsed / fadeDuration), 0, 1 )
        CreditsMusic:SetVolume( JOC.Config.MenuMusicVolume * volMultiplier )
        
        if volMultiplier <= 0 then
            CreditsMusic:Stop()
            CreditsMusic = nil
            JOC.CreditMusicFadeStartTime = nil
        end
    elseif JOC.CreditsOpen then
        JOC.CreditMusicFadeStartTime = nil -- Reset if opened again? 
    end

    if JOC.MainMenuOpen and MenuMusic and CreditsMusic then
        -- Duck menu music if credits music is still fading?
        if not JOC.CreditsOpen then
            MenuMusic:SetVolume( JOC.Config.MenuMusicVolume * 0.2 ) -- Lower volume during fade
        end
    end
end )
