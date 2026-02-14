-- this got really unoptimized really fast but i don't feel like making it better :)

if not file.Exists("ss_map_settings.json", "DATA") then file.Write("ss_map_settings.json", "") end
if not file.Exists("ss_settings.json", "DATA") then file.Write("ss_settings.json", "") end

local maps = util.JSONToTable(file.Read("ss_map_settings.json", "DATA"))
if maps == nil then maps = {} end
local savedSettings = util.JSONToTable(file.Read("ss_settings.json", "DATA"))
if savedSettings == nil then savedSettings = {{}, {}} end

local forceUpdate = 0

local savedServerSettings = savedSettings[1]
local savedClientSettings = savedSettings[2]
local options = {
    "ForceDynamic", "1",
    "UseSunDir", "1",
    "ShadowColor", "187 187 187",
    "ShadowDist", "1000",
    "Disable", "0",
    "ShadowDir", "0.00 0.00 -1.00",
}
local clientOptions = {
    "r_shadowrendertotexture", "1",
    "cl_drawownshadow", "0",
    "DoorShadows", "0",
    "PreferSettings", "1",
    "r_shadow_shortenfactor", "1",
    "r_shadow_lightpos_lerptime", "0.5",
}
local settings = {}
for i = 1, (#options / 2) do
    local setting 
    if savedServerSettings[i] then
        setting = savedServerSettings[i]
    else
        setting = options[i * 2]
    end
    settings[options[i + (i - 1)]] = setting
end

local clientSettings = {}
for i = 1, (#clientOptions / 2) do
    local setting 
    if savedClientSettings[i] then
        setting = savedClientSettings[i]
    else
        setting = clientOptions[i * 2]
    end
    clientSettings[clientOptions[i + (i - 1)]] = setting
end

hook.Add("OnEntityCreated", "OnEntityCreated", function(ent)
    if IsValid(ent) and ent:GetClass() == "prop_door_rotating" then
        forceUpdate = 3
    end
end)

local function ChangeServerCommand(command, value)
    net.Start("ChangeServerCom")
    net.WriteString(command)
    if value then
        net.WriteString(value)
    end
    net.SendToServer()
end

local function LoadShadowSettings(tryMapSettings)
    local currentMapSettings
    if tryMapSettings then
        for id, map in pairs(maps) do
            if map[1] == game.GetMap() then
                currentMapSettings = map
            end
        end
    end

    if clientSettings.PreferSettings == "0" and currentMapSettings == nil then 
        return 
    end

    for i = 1, (#options / 2) do
        local value
        if currentMapSettings ~= nil then
            value = currentMapSettings[i + 1]
        else
            value = settings[options[i + (i - 1)]]
        end
        local command = tostring(i - 1)
        if command == "0" then command = "r_shadowfromanyworldlight" end
        ChangeServerCommand(command, value)
    end
end

hook.Add("InitPostEntity", "SetServerSettings", function()
    for i = 1, (#clientOptions / 2) do
        local name = clientOptions[i + (i - 1)]
        if ConVarExists(name) then
            local value = clientSettings[name]
            RunConsoleCommand(name, value)
        end
    end
    if LocalPlayer():IsAdmin() or game.SinglePlayer() then
        LoadShadowSettings(true)
    end

    forceUpdate = 3
end)

local function stringToVector(input)
    input = input:gsub(",", " "):gsub("%s+", " ")

    local components = {"0.00", "0.00", "-1.00"}
    local i = 1
    for word in input:gmatch("%S+") do
        components[i] = word
        i = i + 1
    end

    local vector = {}
    for _, component in ipairs(components) do
        local number = tonumber(component)
        if number then
            local max = 1
            local min = -1
            if number < min then
                number = min
            elseif number > max then
                number = max
            end
            table.insert(vector, string.format("%.2f", number))
        else
            return "0.00 0.00 -1.00"
        end
    end

    local stringVector = tostring(vector[1]..' '..vector[2]..' '..vector[3])
    return stringVector
end

local clickSound = "buttons/button9.wav"
local resetSound = "buttons/button6.wav"
local saveSound = "buttons/button5.wav"
local errorSound = "buttons/button8.wav"

hook.Add("PopulateToolMenu", "AddShadowsOptions", function()
    spawnmenu.AddToolMenuOption("Options", "Source Shadows", "ShadowAppearance", "Shadow Appearance", "", "", function(panel)
        panel:ClearControls()
        panel:Help("Clientside shadow settings.")
        panel:CheckBox("Detailed Shadows", "r_shadowrendertotexture")
        panel:ControlHelp("Prop shadows will appear as AO like blobs when disabled. Equivalent of setting 'Shadow detail' to 'Low'.")
        panel:CheckBox("Draw Firstperson Shadow", "cl_drawownshadow")
        local doorshadows = panel:CheckBox("Enable Door Shadows", "")
        doorshadows:SetValue(clientSettings.DoorShadows)
        doorshadows.OnChange = function(self, value)
            clientSettings.DoorShadows = value and "1" or "0"
            forceUpdate = 3
        end
        local distance = panel:NumSlider("Shadow Shorten Factor:", "r_shadow_shortenfactor", 0.01, 10, 2)
        distance.OnValueChanged = function(self, value)
            forceUpdate = 2
        end
        panel:ControlHelp("The ratio from 'Shadow Shorten Factor/Shadow Intensity'. The higher the number, the less dramatic the shadow angle.")
        local distance = panel:NumSlider("Shadow Lerp Time:", "r_shadow_lightpos_lerptime", 0, 5, 2)
        panel:ControlHelp("The amount of time (in seconds) it takes for dynamic shadow angles to transfer from one light to another.")
    end)
    spawnmenu.AddToolMenuOption("Options", "Source Shadows", "ShadowSettings", "Shadow Settings", "", "", function(panel)
        panel:ClearControls()
        panel:Help("Serverside shadow settings.")
        if LocalPlayer():IsAdmin() or game.SinglePlayer() then
            local darkBox = vgui.Create("DPanel")
            darkBox:SetBackgroundColor(Color(0, 0, 0, 175))
            darkBox:SetWide(panel:GetWide() - 20)
            darkBox:SetTall(75)
            darkBox:Dock(TOP)
            darkBox:DockMargin(10, 10, 10, 10)
            
            local prefer = darkBox:Add("DCheckBoxLabel")
            prefer:SetText("Prefer Shadow Settings")
            prefer:SetValue(clientSettings.PreferSettings)
            prefer:Dock(TOP)
            prefer:DockMargin(5, 5, 5, 5)
            prefer.OnChange = function(self, value)
                local valueToSet = value and "1" or "0"
                clientSettings.PreferSettings = valueToSet
            end
            prefer:SetTextColor(Color(255, 255, 255))
    
            local preferHelp = darkBox:Add("DLabel")
            preferHelp:SetText("When disabled, shadow settings will not be loaded on server launch. This does not include map specific shadow settings.")
            preferHelp:Dock(TOP)
            preferHelp:DockMargin(5, 5, 5, 5)
            preferHelp:SetTextColor(Color(245, 245, 245))
            preferHelp:SetWrap(true)
            preferHelp:SetSize(darkBox:GetWide() - 20, 40)
            
            panel:AddItem(darkBox)


            local disable = panel:CheckBox("Disable Shadows", "")
            disable:SetValue(settings.Disable)
            disable.OnChange = function(self, value)
                local valueToSet = value and "1" or "0"
                settings.Disable = valueToSet
                ChangeServerCommand("4", valueToSet)
            end
            local dynamic = panel:CheckBox("Force Dynamic Shadows (Single Player Only)", "")
            dynamic:SetValue(settings.ForceDynamic)
            dynamic.OnChange = function(self, value)
                local valueToSet = value and "1" or "0"
                settings.ForceDynamic = valueToSet
                ChangeServerCommand("r_shadowfromanyworldlight", valueToSet)
            end
            panel:ControlHelp("Shadows will be projected by the nearest world light. May appear finicky on certain maps.")
            local sundir = panel:CheckBox("Use Sun Direction", "")
            sundir:SetValue(settings.UseSunDir)
            sundir.OnChange = function(self, value)
                local valueToSet = value and "1" or "0"
                settings.UseSunDir = valueToSet
                ChangeServerCommand("1", valueToSet)
            end
            panel:ControlHelp("Uses the sun (if there is one) for shadow direction. This will be used in favor of 'Shadow Direction'.")
            panel:Help("Shadow Direction:")
            local direction = vgui.Create("DTextEntry")
            direction:SetPlaceholderText("0.00 0.00 -1.00")
            direction:SetValue(stringToVector(settings.ShadowDir))
            panel:AddItem(direction)
            panel:ControlHelp("Shadow direction in radians. One way to get this vector is to toggle 'Use Sun Direction' and spawn the sun editor. Use 'r_shadowdir' in the console to print the shadow direction.")
            direction.OnLoseFocus = function(self)
                local vector = stringToVector(self:GetValue())
                settings.ShadowDir = vector
                ChangeServerCommand("5", vector)
                timer.Simple(0.02, function() 
                    self:SetValue(vector)
                end)
            end
            local distance = panel:NumSlider("Max Shadow Distance:", "", 0, 10000, 0)
            local dist = settings.ShadowDist
            distance:SetValue(dist)
            distance.OnValueChanged = function(self, value)
                settings.ShadowDist = value
                ChangeServerCommand("3", value)
            end
            local colorMixer = vgui.Create("DColorMixer")
            colorMixer:SetLabel("Shadow Color")
            colorMixer:SetPalette(true)
            colorMixer:SetAlphaBar(false)
            colorMixer:SetWangs(true)
            local r, g, b = settings.ShadowColor:match("(%d+) (%d+) (%d+)")
            colorMixer:SetColor(Color(r, g, b))
            local colorToSet = r..' '..g..' '..b
            settings.ShadowColor = colorToSet
            colorMixer.ValueChanged = function(self, color)
                local value = tostring(color.r .. ' ' .. color.g .. ' ' .. color.b)
                settings.ShadowColor = value
                ChangeServerCommand("2", value)
            end
            panel:AddItem(colorMixer)
            
            local button = vgui.Create("DButton")
            button:SetText("Reload shadow settings")
            button.DoClick = function()
                LoadShadowSettings(false)

                surface.PlaySound(clickSound)
            end
            panel:AddItem(button)

            local button = vgui.Create("DButton")
            button:SetText("Reload custom map settings")
            button.DoClick = function()
                LoadShadowSettings(true)

                surface.PlaySound(clickSound)
            end
            panel:AddItem(button)

            local button = vgui.Create("DButton")
            button:SetText("Reload map settings")
            button.DoClick = function()
                ChangeServerCommand("ResetToDefault")

                surface.PlaySound(clickSound)
            end
            panel:AddItem(button)

            local divider = vgui.Create("DPanel")
            divider:SetBackgroundColor(Color(0, 0, 0, 0))
            divider:SetWide(panel:GetWide() - 20)
            divider:SetTall(5)
            divider:Dock(TOP)
            panel:AddItem(divider)

            local button = vgui.Create("DButton")
            button:SetText("Reset to default")
            button.DoClick = function()
                prefer:SetValue(clientOptions[8] == "1" and true or false)
                disable:SetValue(options[10] == "1" and true or false)
                dynamic:SetValue(options[2] == "1" and true or false)
                sundir:SetValue(options[4] == "1" and true or false)
                local dir = options[12]
                direction:SetValue(dir)
                settings.ShadowDir = dir
                ChangeServerCommand("5", dir)
                local dist = options[8]
                distance:SetValue(dist)
                settings.ShadowDist = dist
                ChangeServerCommand("3", dist)
                local r, g, b = options[6]:match("(%d+) (%d+) (%d+)")
                colorMixer:SetColor(Color(r, g, b))

                surface.PlaySound(resetSound)
            end
            panel:AddItem(button)
        else
            panel:Help("You need to be an admin to access these settings!")
        end
    end)

    spawnmenu.AddToolMenuOption("Options", "Source Shadows", "MapSettings", "Map Settings", "", "", function(panel)
        panel:ClearControls()
        panel:Help("Map specific shadow settings.")
        if LocalPlayer():IsAdmin() or game.SinglePlayer() then
            local disable
            local dynamic
            local sundir
            local distance

            local direction = vgui.Create("DTextEntry")
            direction:SetPlaceholderText("0.00 0.00 -1.00")
            direction.OnLoseFocus = function(self)
                local vector = stringToVector(self:GetValue())
                timer.Simple(0.02, function() 
                    self:SetValue(vector)
                end)
            end

            local colorMixer = vgui.Create("DColorMixer")
            colorMixer:SetLabel("Shadow Color")
            colorMixer:SetPalette(true)
            colorMixer:SetAlphaBar(false)
            colorMixer:SetWangs(true)
            panel:AddItem(colorMixer)

            local list = vgui.Create("DListView")
            list:SetMultiSelect(false)
            list:AddColumn("Map")
            list.OnRowSelected = function(panel, rowIndex, row)
                local mapSettings = maps[rowIndex]

                dynamic:SetValue(mapSettings[2] == "1" and true or false)
                sundir:SetValue(mapSettings[3] == "1" and true or false)
                local r, g, b = mapSettings[4]:match("(%d+) (%d+) (%d+)")
                colorMixer:SetColor(Color(r, g, b))
                distance:SetValue(mapSettings[5])
                disable:SetValue(mapSettings[6] == "1" and true or false)  
                direction:SetValue(mapSettings[7])
            end
            for id, map in pairs(maps) do
                list:AddLine(map[1])
            end
            list:SetSize(100, 200)
            panel:Help("Map name")
            local map_name_field = vgui.Create("DTextEntry")
            map_name_field:SetPlaceholderText("gm_construct")
            panel:AddItem(map_name_field)
            local add_button = vgui.Create("DButton")
            add_button:SetText("Add map")    
            add_button.DoClick = function()
                if map_name_field:GetValue() == "" then return end
                local defaultSettings = {map_name_field:GetValue()}
                for i = 1, (#options / 2) do
                    table.insert(defaultSettings, options[i * 2])
                end
                table.insert(maps, defaultSettings)
                file.Write("ss_map_settings.json", util.TableToJSON(maps))
                list:AddLine(map_name_field:GetValue())
            end
            panel:AddItem(add_button)
            local remove_button = vgui.Create("DButton")
            remove_button:SetText("Delete map")
            remove_button.DoClick = function()
                local id = list:GetSelectedLine()
                local lines = list:GetLines()
                if id == nil or lines == nil then return end
                maps[id] = ""

                for i = #maps, 1, -1 do
                    if maps[i] ~= "" then
                        break
                    end
                    table.remove(maps, i)
                end

                file.Write("ss_map_settings.json", util.TableToJSON(maps))
                list:RemoveLine(id)
            end
            panel:AddItem(remove_button)
            panel:AddItem(list)
            
            disable = panel:CheckBox("Disable Shadows", "")

            dynamic = panel:CheckBox("Force Dynamic Shadows (Single Player Only)", "")
            panel:ControlHelp("Shadows will be projected by the nearest world light. May appear finicky on certain maps.")

            sundir = panel:CheckBox("Use Sun Direction", "")
            panel:ControlHelp("Uses the sun (if there is one) for shadow direction. This will be used in favor of 'Shadow Direction'.")

            panel:Help("Shadow Direction:")
            panel:AddItem(direction)
            panel:ControlHelp("Shadow direction in radians. One way to get this vector is to toggle 'Use Sun Direction' and spawn the sun editor. Use 'r_shadowdir' in the console to print the shadow direction.")

            distance = panel:NumSlider("Max Shadow Distance:", "", 0, 10000, 0)
            panel:AddItem(colorMixer)

            local button = vgui.Create("DButton")
            button:SetText("Save shadow settings")
            button.DoClick = function()
                local id = list:GetSelectedLine()
                if id == nil then surface.PlaySound(errorSound) return end
                local color = colorMixer:GetColor()
                local mapSettings = {
                    list:GetLine(id):GetValue(1),
                    dynamic:GetChecked() and "1" or "0",
                    sundir:GetChecked() and "1" or "0",
                    tostring(color.r .. ' ' .. color.g .. ' ' .. color.b),
                    tostring(math.floor(distance:GetValue() + 0.4)),
                    disable:GetChecked() and "1" or "0",
                    direction:GetValue()
                }
                maps[id] = mapSettings
                file.Write("ss_map_settings.json", util.TableToJSON(maps))

                surface.PlaySound(saveSound)
            end
            panel:AddItem(button)
        else
            panel:Help("You need to be an admin to access these settings!")
        end
    end)
end)

hook.Add("PostRender", "ForceShadowUpdate", function()
    if forceUpdate > 0 then
        local entityList = ents.GetAll()
        for i, entity in pairs(entityList) do
            if IsValid(entity) then
                entity:MarkShadowAsDirty()
                if forceUpdate == 2 or entity:IsPlayer() or entity:IsNPC() then
                    entity:DestroyShadow()
                    entity:CreateShadow()
                elseif entity:GetClass() == "prop_door_rotating" then
                    local value = clientSettings.DoorShadows == "1" and true or false
                    entity:DrawShadow(value)
                    if value then
                        entity:CreateShadow()
                    else
                        entity:DestroyShadow()
                    end
                end
            end
        end
        forceUpdate = 0
    end
end)

net.Receive("CallShadowUpdate", function()
    local intensity = tonumber(net.ReadString(1))
    forceUpdate = intensity
end)

hook.Add("ShutDown", "ClientLeave", function()
    local order = {{}, {}}
    for _ = 1, 2 do
        local optionType = _ == 1 and options or clientOptions
        local orderTable = order[_]
        for i = 1, (#optionType / 2) do
            orderTable[optionType[i + (i - 1)]] = i
        end
    end

    local settingsTable = {}
    for id, setting in pairs(settings) do
        settingsTable[order[1][id]] = setting
    end

    local clientSettingsTable = {}
    for id, setting in pairs(clientSettings) do
        if ConVarExists(id) then setting = GetConVar(id):GetString() end
        clientSettingsTable[order[2][id]] = setting
    end

    savedSettings[1] = settingsTable
    savedSettings[2] = clientSettingsTable
    file.Write("ss_settings.json", util.TableToJSON(savedSettings))

    local strippedMapData = {}
    for i, data in ipairs(maps) do
        if data ~= "" then
            table.insert(strippedMapData, data)
        end
    end
    file.Write("ss_map_settings.json", util.TableToJSON(strippedMapData))

    if game.SinglePlayer() then
        RunConsoleCommand("r_shadowfromanyworldlight", "0")
    end
end)