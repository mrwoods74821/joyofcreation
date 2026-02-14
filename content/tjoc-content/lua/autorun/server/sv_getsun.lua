util.AddNetworkString("DynamicFogGetSun")

hook.Add("PlayerInitialSpawn", "DynamicFogGetSun", function(ply)
    local env_sun = ents.FindByClass("env_sun")
    if not env_sun or #env_sun == 0 then
        net.Start("DynamicFogGetSun")
        net.WriteColor(Color(0,0,0,0))
        net.Send(ply)
        return
    end

    env_sun = env_sun[1]

    local str_color = env_sun:GetSaveTable()["suncolor"]
    local split = string.Split(str_color, " ")
    local sun_color = Color(tonumber(split[1]), tonumber(split[2]), tonumber(split[3]), 255)
    net.Start("DynamicFogGetSun")
    net.WriteColor(sun_color)
    net.Send(ply)
end)