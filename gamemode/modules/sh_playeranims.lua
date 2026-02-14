-- Player Interaction Animations Module
JOC = JOC or {}

-- 1. Camera Interaction (Static Pose)
-- We use CalcMainActivity to override the player's base animation (idle/walk) 
-- while they are viewing the monitor.
hook.Add("CalcMainActivity", "JOC_Anims_Main", function(ply, velocity)
    if ply:GetNWBool("JOC_UsingCameras") then
        local seq = ply:LookupSequence("sit_zen")
        if seq and seq ~= -1 then
            return -1, seq -- Return -1 for ACT to force the sequence
        end
    end
    
    -- When using a door, players are frozen/locked. 
    -- We could return a "reaching" or "staring" pose here too if desired,
    -- but currently we use a Gesture for the initial "reach".
end)

-- Ensure the bones are updated for the animations
hook.Add("UpdateAnimation", "JOC_Anims_Update", function(ply, velocity, maxseqgroundspeed)
    if ply:GetNWBool("JOC_UsingCameras") then
        ply:SetCycle((CurTime() * 0.5) % 1) -- Slow breathing/zen loop
        return true
    end
end)
