JOC = JOC or {}
JOC.Config = JOC.Config or {}

-- Menu Configuration
JOC.Config.MenuPos = Vector( 4215.031250, -1961.316162, 12.531250 )
JOC.Config.MenuAng = Angle( 4.833892, 2.508338, 0.000000 )

-- Client-side View/Menu Pos (Slightly different from spawn pos)
JOC.Config.ViewMenuPos = Vector( 4249.067383, -1956.066162, 4.281250 )
JOC.Config.ViewMenuAng = Angle( 0.291667, 0.163913, -0.074250 )

-- NPC Spawn Position (Menu)
JOC.Config.MenuNPCPos = Vector( 4886.758301, -1956.033691, 12.531250 )
JOC.Config.MenuNPCAng = Angle( 0, 179.734314, 0 )

-- Game Spawn (The Room)
JOC.Config.GamePos = Vector( 123.855949, -76.577477, 41.031250 )
JOC.Config.GameAng = Angle( -0.693982, -89.149254, 0.000000 )

-- UI Configuration
JOC.Config.UIScale = 0.05
JOC.Config.UIWidth = 800
JOC.Config.UIHeight = 600
JOC.Config.MenuMusicVolume = 0.5
JOC.Config.CreditFadeDuration = 2
JOC.Config.CreditDelay = 0
JOC.Config.GameFadeDuration = 10
JOC.Config.GameFadeHold = 2
JOC.Config.WalkSpeed = 100
JOC.Config.RunSpeed = 100
JOC.Config.JumpPower = 0 -- 0 to disable jumping
JOC.Config.FlashlightLag = 0 -- Higher = more drag/lag (0.9 = very slow)
JOC.Config.FlashlightFOV = 65
JOC.Config.FlashlightBrightness = 2.5

-- Viewbob Settings
JOC.Config.ViewbobEnabled = true
JOC.Config.ViewbobIntensityPos = 1.5
JOC.Config.ViewbobIntensityAng = 0.5
JOC.Config.ViewbobSpeed = 1.2

-- Cinematic Smoothing
JOC.Config.ViewSmoothingEnabled = true
JOC.Config.ViewSmoothingIntensity = 15 -- Higher = more responsive / less lag
JOC.Config.StairSmoothingEnabled = true
JOC.Config.StairSmoothingSpeed = 8 -- Lower = smoother stairs
JOC.Config.ViewPitchMax = 50 -- Maximum look down angle (Standard is 89)
JOC.Config.ViewPitchMin = -70 -- Maximum look up angle (Standard is -89)

-- Footsteps
JOC.Config.FootstepVolume = 0.35
JOC.Config.FootstepInterval = 0.5 -- Seconds between steps
-- Ambience Settings
JOC.Config.AmbienceVolume = 0.15
JOC.Config.NoiseVolume = 1.0 -- Full volume for noise layers
JOC.Config.SFXVolume = 0.25
JOC.Config.SFXMinInterval = 10 -- Minimum seconds between randomized SFX
JOC.Config.SFXMaxInterval = 120 -- Maximum seconds between randomized SFX

-- Difficulty Scaling (Based on Freddy Flashes 0-12)
JOC.Config.Difficulty = {
    [1] = { -- Phase 1: 0-2 Flashes (Less Aggressive Freddy - Learning Phase)
        FreddyMove = {15, 30},
        FailTimer = 120,
        BonnieSpawn = nil, -- Inactive
        FoxySpawn = nil    -- Inactive
    },
    [2] = { -- Phase 2: 3-5 Flashes (Freddy slows, Bonnie joins)
        FreddyMove = {25, 50},
        FailTimer = 60,
        BonnieSpawn = {45, 90}, 
        FoxySpawn = nil
    },
    [3] = { -- Phase 3: 6-8 Flashes (Freddy slows more, Foxy joins)
        FreddyMove = {40, 80},
        FailTimer = 30,
        BonnieSpawn = {35, 70},
        FoxySpawn = {50, 100}
    },
    [4] = { -- Phase 4: 9-11 Flashes (Freddy is slow, but all are active)
        FreddyMove = {70, 120},
        FailTimer = 30,
        BonnieSpawn = {20, 45},
        FoxySpawn = {30, 50}
    }
}
