net.DrG_Receive('tjocsm_jumpscare', function(ent, stopJumpscare, ply, headBone)
    if LocalPlayer() ~= ply or not ent:IsValid() then return end

    local hookName = 'tjocsm_jumpscare_' .. tostring(ent)

    if stopJumpscare then
        return hook.Remove('CalcView', hookName)
    end

    local shakeX, shakeY = 0, 0
    local radius = 2

    local transitionStart

    hook.Add('CalcView', hookName, function(ply, origin, angles)
        if not ent:IsValid() or not ply:Alive() then
            hook.Remove('PreDrawViewModel', hookName)
            return hook.Remove('CalcView', hookName)
        end

        local pos = ent:GetBonePosition(headBone)
        if not pos then return end

        local isSpringtrap = ent:GetClass() == 'npc_drg_zaurzo_ignited_springtrap'
        local sys = SysTime()

        local vec = pos + vector_up * ent.JumpscareAnimOffsetUp + ent:GetForward() * (ent.JumpscareAnimOffsetForward + (isSpringtrap and (math.cos(sys * 22) * 4) or 0))
        local ang = (ent:GetForward() * -1):Angle()
        
        -- https://gamedev.stackexchange.com/questions/9607/moving-an-object-in-a-circular-path
        -- (I suck at math!)
        shakeX = math.cos(sys * 40) * radius
        shakeY = math.sin(sys * 40) * radius

        if not transitionStart then
            transitionStart = RealTime()
        end

        -- Camera transition
        local transitionProgress = math.Clamp((RealTime() - transitionStart) / 0.1, 0, 1)

        local newOrigin = Vector(vec.x + shakeX, vec.y, (vec.z + shakeY) - math.sin(sys * 8) * 3)
        local newAngles
        
        if not isSpringtrap then
            newAngles = Angle(ang.x + -shakeX * 2, ang.y, ang.z + -shakeY * 2)
        else
            newAngles = Angle(ang.x, ang.y, ang.z + math.Clamp(math.cos(sys * 40), -0.4, 1) * 20)
        end

        return {
            origin = LerpVector(transitionProgress, origin, newOrigin),
            angles = LerpAngle(transitionProgress, angles, newAngles),
        }
    end)
end)