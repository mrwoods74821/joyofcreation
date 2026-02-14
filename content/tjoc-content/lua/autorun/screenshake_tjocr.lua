if CLIENT then

    net.Receive("tjocr_ChicaScreenShake", function()
        local intensity = net.ReadFloat() || 0
        intensity = math.Clamp(intensity, 0, 1)
        if intensity <= 0 then return end
        local ply = LocalPlayer()
        if !IsValid(ply) then return end
        local amp   = 5 * intensity
        local freq  = 5
        local dur   = 0.1
        local rad   = 1
        util.ScreenShake(ply:GetPos(), amp, freq, dur, rad) -- Note for lorelius: right here we use util.ScreenShake cuz it's ez to modify
    end)

end
