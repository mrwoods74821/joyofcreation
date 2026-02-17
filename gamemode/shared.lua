GM.Name = "The Joy of Creation"
GM.Author = "dayflare"

function GM:Initialize()
    self.BaseClass.Initialize( self )
end

-- Player Restrictions

-- Disable crouch
function GM:OnPlayerHitGround(ply, inWater, onFloater, speed)
    if ply:Crouching() then
        ply:SetDuckSpeed(0)
        ply:SetUnDuckSpeed(0)
    end
end

hook.Add("StartCommand", "JOC_DisableCrouch", function(ply, cmd)
    if cmd:KeyDown(IN_DUCK) then
        cmd:RemoveKey(IN_DUCK)
    end
end)

-- Disable jump
function GM:PlayerShouldTakeDamage(ply, attacker)
    return true
end

hook.Add("StartCommand", "JOC_DisableJump", function(ply, cmd)
    if cmd:KeyDown(IN_JUMP) then
        cmd:RemoveKey(IN_JUMP)
    end
end)

-- Disable chatbox and all messages
function GM:PlayerCanSeePlayersChat(text, teamOnly, listener, speaker)
    return false
end

function GM:ChatText(playerindex, playername, text, filtertype)
    return true -- Suppress all chat messages
end

hook.Add("PlayerSay", "JOC_DisableChat", function(ply, text, team)
    return "" -- Block all chat
end)

-- Disable voice chat
function GM:PlayerCanHearPlayersVoice(listener, talker)
    return false
end

-- Disable default flashlight
function GM:PlayerSwitchFlashlight(ply, enabled)
    return false
end

-- Limit downward view angle (prevent looking fully down)
hook.Add("CreateMove", "JOC_LimitViewAngle", function(cmd)
    local ang = cmd:GetViewAngles()
    
    -- Limit pitch (up/down angle)
    -- Pitch > 0 = looking down, Pitch < 0 = looking up
    -- Limit downward view to 60 degrees (prevents looking straight down at 90)
    if ang.p > 60 then
        ang.p = 60
        cmd:SetViewAngles(ang)
    end
end)

if CLIENT then
    -- Hide other players only while the global jumpscare sequence is active.
    hook.Add("ShouldDrawPlayer", "JOC_HidePlayersDuringJumpscare", function(ply)
        if not GetGlobalBool("JOC_HidePlayersDuringJumpscare", false) then return end
        if not IsValid(LocalPlayer()) then return end
        if ply == LocalPlayer() then return end

        return false
    end)
end
