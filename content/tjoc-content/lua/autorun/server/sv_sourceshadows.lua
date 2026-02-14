local SourceShadows = {}
local cachedSettings = {}
local defaultMapSettings = {}
local envSun
local envShadowControl

local settings = {
    "color",
    "distance",
    "disableallshadows",
    "angles"
}
local function isInSettings(k)
    for i, v in ipairs(settings) do
        if v == k then return i end
    end
    return false
end

net.Receive("ChangeServerCom", function(len, ply)
    if ply:IsAdmin() or game.SinglePlayer() then
        local setting = net.ReadString(1)
        local value = net.ReadString(2)
        local number = tonumber(setting)
        if number then
            if number == 5 then
                local vector = {}
                for num in string.gmatch(value, "%S+") do
                    table.insert(vector, tonumber(num))
                end
                value = tostring(Vector(vector[1], vector[2], vector[3]):Angle())
            end
            SourceShadows[number] = value
        else
            local updateIntensity = 1
            if setting == "ResetToDefault" then
                updateIntensity = 2
                
                 if game.SinglePlayer() then 
                    RunConsoleCommand("r_shadow_allowdynamic", "0")
                    RunConsoleCommand("r_shadowfromanyworldlight", "0")
                end 
                
                SourceShadows[1] = "0"

                for key, value in pairs(defaultMapSettings) do
                    if key == "direction" then
                        SourceShadows[5] = tostring(value:Angle())
                    else
                        local index = isInSettings(key)
                        if index then
                            SourceShadows[index + 1] = value
                        end
                    end
                end
            else
                if setting == "r_shadowfromanyworldlight" then 
                    if not game.SinglePlayer() then return end 
                    updateIntensity = 2

                    RunConsoleCommand("r_shadow_allowdynamic", value and "0" or "1")
                end
                RunConsoleCommand(setting, value)
            end
            net.Start("CallShadowUpdate") 
            net.WriteString(tostring(updateIntensity)) 
            net.Broadcast()
        end
    end
end)

hook.Add("InitPostEntity", "SetupEnvSun", function()
    local shadowControlList = ents.FindByClass("shadow_control")
    if #shadowControlList > 0 then
        envShadowControl = shadowControlList[1]

        defaultMapSettings = envShadowControl:GetKeyValues()
    else
        local newShadowControl = ents.Create("shadow_control")
        newShadowControl:Spawn()
        envShadowControl = newShadowControl

        defaultMapSettings = {["disableallshadows"] = true}
    end
    envShadowControl:SetKeyValue("enableshadowsfromlocallights", "1")

    local envSunList = ents.FindByClass("env_sun")
    if #envSunList > 0 then
        envSun = envSunList[1]
    end
end)

hook.Add("Think", "SunDirection", function()
    if IsValid(envShadowControl) then
        for i = 2, #SourceShadows do
            if cachedSettings[i] != SourceShadows[i] then
                cachedSettings[i] = SourceShadows[i]
                if i == 5 and SourceShadows[1] == "1" and IsValid(envSun) then return end
                envShadowControl:SetKeyValue(settings[i - 1], SourceShadows[i])
                if i == 3 or i == 5 then 
                    net.Start("CallShadowUpdate") 
                    net.WriteString("1") 
                    net.Broadcast() 
                end
            end
        end
    end

    if SourceShadows[1] == "1" and SourceShadows[4] == "0" then
        if IsValid(envSun) and IsValid(envShadowControl) then
            local sunDirection = envSun:GetKeyValues()["sun_dir"]
            sunDirection:Mul(-1)

            if cachedSettings[1] != sunDirection then
                cachedSettings[1] = sunDirection
                envShadowControl:SetKeyValue("angles", tostring(cachedSettings[1]:Angle()))
                net.Start("CallShadowUpdate") 
                net.WriteString("1") 
                net.Broadcast()
            end
        end
    elseif cachedSettings[1] != nil then
        cachedSettings[1] = nil
        envShadowControl:SetKeyValue("angles", SourceShadows[5])
        net.Start("CallShadowUpdate") 
        net.WriteString("1") 
        net.Broadcast()
    end
end)