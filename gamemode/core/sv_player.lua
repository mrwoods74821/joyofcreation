JOC = JOC or {}
JOC.GameStartTime = 0

function GM:PlayerSpawn( ply )
    self.BaseClass.PlayerSpawn( self, ply )
    ply:SetGravity( 1, 600 )
    ply:SetupHands()
    
    -- Disable Player-to-Player Collisions
    ply:SetCollisionGroup( COLLISION_GROUP_WEAPON )

    ply:SetJumpPower( JOC.Config.JumpPower or 0 )
    ply:AllowFlashlight( false )

    -- Reset state flags to prevent logic "sticking" between rounds (Bug: Forced View)
    ply:SetNWBool("JOC_IsUsingDoor", false)
    ply:SetNWBool("JOC_IsGliding", false)
    ply:SetNWBool("JOC_InJumpscare", false)
    ply:SetNWBool("JOC_UsingCameras", false)

    -- Set Custom Playermodel
    ply:SetModel("models/player/milky_ports/littleguyscp.mdl")
    ply:SetupHands()
    
    timer.Simple( 0, function()
        if IsValid( ply ) then
            ply:SetModel("models/player/milky_ports/littleguyscp.mdl") -- Double check
            ply:SetPos( JOC.Config.MenuPos )
            ply:SetEyeAngles( JOC.Config.MenuAng )
            ply:Freeze( true ) -- Freeze inside timer to ensure it sticks
            ply:SetNWBool("JOC_InMenu", true)
        end
    end )
end

function GM:PlayerLoadout( ply )
    self.BaseClass.PlayerLoadout( self, ply )
end

concommand.Add( "joc_play", function( ply )
    if not IsValid( ply ) then return end
    
    local targetPos = JOC.Config.GamePos
    
    -- Snap to ground logic
    local tr = util.TraceLine( {
        start = targetPos + Vector( 0, 0, 10 ), -- Start slightly above
        endpos = targetPos - Vector( 0, 0, 1000 ), -- Trace far down
        filter = ply
    } )
    
    if tr.Hit then
        targetPos = tr.HitPos
    end

    ply:Freeze(true)
    ply:SetNWBool("JOC_InMenu", false)

    -- Trigger Phone Call System
    if JOC.Phone and JOC.Phone.TriggerCall then
        JOC.Phone.TriggerCall(5)
    end
    
    -- Trigger Game Start (AI, etc.)
    print("[JOC] Game Started")
    JOC.GameStartTime = CurTime()
    hook.Run("JOC_GameStart")
    
    timer.Simple( 5, function()
        if IsValid( ply ) then
            ply:Freeze(false)
        end
    end )
    
    ply:SetPos(targetPos)
    ply:SetEyeAngles(JOC.Config.GameAng)
    
    -- Force angles again after a short delay to override any client-side jitters or early smoothing
    timer.Simple( 0.1, function()
        if IsValid( ply ) then
            ply:SetEyeAngles( JOC.Config.GameAng )
        end
    end )
    
    ply:SetModel("models/player/milky_ports/littleguyscp.mdl")
    ply:SetupHands()
    
    ply:SetWalkSpeed(JOC.Config.WalkSpeed or 200)
    ply:SetRunSpeed(JOC.Config.RunSpeed or 400)
    ply:SetJumpPower( JOC.Config.JumpPower or 0 )
    ply:AllowFlashlight( false )
end )

-- Nuke the default flashlight if it somehow gets turned on
hook.Add( "Think", "JOC_FlashlightForceOff", function()
    for _, ply in ipairs( player.GetAll() ) do
        if ply:FlashlightIsOn() then
            ply:Flashlight( false )
        end
    end
end )
