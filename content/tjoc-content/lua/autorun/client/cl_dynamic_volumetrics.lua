local sun_color = sun_color or Color(0,0,0,0)

local fog_color_r, fog_color_g, fog_color_b = render.GetFogColor()

local function DynamicVolumetricsInit()
    ply = LocalPlayer()

    local color_cvar_r = GetConVar("dynamic_volumetric_ent_color_r")
    local color_cvar_g = GetConVar("dynamic_volumetric_ent_color_g")
    local color_cvar_b = GetConVar("dynamic_volumetric_ent_color_b")
    local color_cvar_a = GetConVar("dynamic_volumetric_ent_color_a")
    local boxsize_cvar = GetConVar("dynamic_volumetric_ent_boxsize")
    local subdivisions_cvar = GetConVar("dynamic_volumetric_ent_subdivisions")
    local blur_cvar = GetConVar("dynamic_volumetric_ent_blur")

    local volumetric_ent = ents.CreateClientside("volume_cloud") -- create the volumetric entity
    volumetric_ent:Spawn()
    volumetric_ent:Setsize_x(boxsize_cvar:GetInt())
    volumetric_ent:Setsize_y(boxsize_cvar:GetInt())
    volumetric_ent:Setsize_z(boxsize_cvar:GetInt())
    volumetric_ent:Setsubdivisions(subdivisions_cvar:GetInt())
    volumetric_ent:Setblur(blur_cvar:GetInt())
    volumetric_ent:SetColor(Color(color_cvar_r:GetInt(), color_cvar_g:GetInt(), color_cvar_b:GetInt(), color_cvar_a:GetInt()))

    if GetConVar("dynamic_volumetric_ent_use_suncolor"):GetBool() then
        if sun_color ~= Color(0,0,0,0) then
            volumetric_ent:SetColor(Color(sun_color.r, sun_color.g, sun_color.b, color_cvar_a:GetInt()))
        end
    elseif not GetConVar("dynamic_volumetric_ent_use_mapfogcolor"):GetBool() then
        volumetric_ent:SetColor(Color(color_cvar_r:GetInt(), color_cvar_g:GetInt(), color_cvar_b:GetInt(), color_cvar_a:GetInt()))
    end

    if GetConVar("dynamic_volumetric_ent_use_mapfogcolor"):GetBool() then
        if Color(fog_color_r, fog_color_g, fog_color_b) ~= Color(0,0,0) then
            volumetric_ent:SetColor(Color(fog_color_r, fog_color_g, fog_color_b, color_cvar_a:GetInt()))
        end
    elseif not GetConVar("dynamic_volumetric_ent_use_suncolor"):GetBool() then
        volumetric_ent:SetColor(Color(color_cvar_r:GetInt(), color_cvar_g:GetInt(), color_cvar_b:GetInt(), color_cvar_a:GetInt()))
    end

    volumetric_ent:Setenvironment_fog(false)
    volumetric_ent:Seteffect_ring(false)

    if IsValid(ply.dynamic_volumetric_ent) then -- if the player already has a volumetric entity, clone the settings and remove the old entity
        ply.dynamic_volumetric_ent:Remove()
    end

    ply.dynamic_volumetric_ent = volumetric_ent -- set the player's volumetric entity to the new entity

    function volumetric_ent:Think()
        local pos = EyePos()
        local offset = Vector(boxsize_cvar:GetInt(),boxsize_cvar:GetInt(),boxsize_cvar:GetInt()) / subdivisions_cvar:GetInt() * 0.5
        self:SetPos(pos + (subdivisions_cvar:GetInt() % 2 == 0 and offset or Vector()))
    end

    timer.Remove(tostring(ply) .. "UpdateDynamicVolumetric") -- remove the old timer if it exists
end

hook.Add("InitPostEntity", "DynamicVolumetricsInit", function()
    timer.Simple(0, function()
        DynamicVolumetricsInit()
    end)
end)

net.Receive("DynamicFogGetSun", function()
    sun_color = net.ReadColor()
    if IsValid(LocalPlayer().dynamic_volumetric_ent) then
        if GetConVar("dynamic_volumetric_ent_use_suncolor"):GetBool() then
            if sun_color == Color(0,0,0,0) then
                chat.AddText(Color(255,0,0), "Dynamic Volumetric Fog Warning", Color(255,255,255), ": There is no sun entity on the map! The sun color cannot be used!")
                return
            end
            volumetric_ent:SetColor(Color(sun_color.r, sun_color.g, sun_color.b, color_cvar_a:GetInt()))
        elseif not GetConVar("dynamic_volumetric_ent_use_mapfogcolor"):GetBool() then
            volumetric_ent:SetColor(Color(color_cvar_r:GetInt(), color_cvar_g:GetInt(), color_cvar_b:GetInt(), color_cvar_a:GetInt()))
        end
    end
end)

CreateClientConVar("dynamic_volumetric_ent_enabled", 1, true, true)
CreateClientConVar("dynamic_volumetric_ent_color_r", 255, true, true)
CreateClientConVar("dynamic_volumetric_ent_color_g", 255, true, true)
CreateClientConVar("dynamic_volumetric_ent_color_b", 255, true, true)
CreateClientConVar("dynamic_volumetric_ent_color_a", 60, true, true)
CreateClientConVar("dynamic_volumetric_ent_boxsize", 2000, true, true, nil, 0, 10000)
CreateClientConVar("dynamic_volumetric_ent_subdivisions", 200, true, true, nil, 0, 1000)
CreateClientConVar("dynamic_volumetric_ent_blur", 8, true, true, nil, 0, 16)
CreateClientConVar("dynamic_volumetric_ent_use_suncolor", 0, true, true)
CreateClientConVar("dynamic_volumetric_ent_use_mapfogcolor", 0, true, true)

hook.Add("PopulateToolMenu", "Dynamic Volumetric Fog Settings", function()
    spawnmenu.AddToolMenuOption("Utilities", "Dynamic Volumetric Fog", "Dynamic_Volumetric_Fog_Menu", "#Options", "", "", function(panel)
        local ply = LocalPlayer()

        panel:ClearControls()

        panel:ToolPresets("dynamic_volumetric_fog_presets", {
            ["dynamic_volumetric_ent_color_r"] = 255,
            ["dynamic_volumetric_ent_color_g"] = 255,
            ["dynamic_volumetric_ent_color_b"] = 255,
            ["dynamic_volumetric_ent_color_a"] = 60,
            ["dynamic_volumetric_ent_boxsize"] = 2000,
            ["dynamic_volumetric_ent_subdivisions"] = 200,
            ["dynamic_volumetric_ent_blur"] = 8,
            ["dynamic_volumetric_ent_use_suncolor"] = 0,
            ["dynamic_volumetric_ent_use_mapfogcolor"] = 0
        })

        local enabled_checkbox = vgui.Create("DCheckBoxLabel", panel)
        enabled_checkbox:SetText("Enable Dynamic Volumetric Fog")
        enabled_checkbox:SetChecked(GetConVar("dynamic_volumetric_ent_enabled"):GetBool())
        enabled_checkbox:SetConVar("dynamic_volumetric_ent_enabled")
        panel:AddItem(enabled_checkbox)

        function enabled_checkbox:OnChange(val)
            if val == true then
                DynamicVolumetricsInit()
            elseif IsValid(ply.dynamic_volumetric_ent) then
                ply.dynamic_volumetric_ent:Remove()
            end
        end

        local color_picker = vgui.Create("DColorMixer", panel)

        color_picker:SetConVarR("dynamic_volumetric_ent_color_r")
        color_picker:SetConVarG("dynamic_volumetric_ent_color_g")
        color_picker:SetConVarB("dynamic_volumetric_ent_color_b")
        color_picker:SetConVarA("dynamic_volumetric_ent_color_a")
        color_picker:SetColor(Color(GetConVar("dynamic_volumetric_ent_color_r"):GetInt(), GetConVar("dynamic_volumetric_ent_color_g"):GetInt(), GetConVar("dynamic_volumetric_ent_color_b"):GetInt(), GetConVar("dynamic_volumetric_ent_color_a"):GetInt()))

        panel:AddItem(color_picker)

        function color_picker:ValueChanged(col)
            if not IsValid(ply.dynamic_volumetric_ent) then return end
            if GetConVar("dynamic_volumetric_ent_use_suncolor"):GetBool() then
                ply.dynamic_volumetric_ent:SetColor(Color(sun_color.r, sun_color.g, sun_color.b, col.a))
            elseif not GetConVar("dynamic_volumetric_ent_use_mapfogcolor"):GetBool() then
                ply.dynamic_volumetric_ent:SetColor(col)
            end

            if GetConVar("dynamic_volumetric_ent_use_mapfogcolor"):GetBool() then
                ply.dynamic_volumetric_ent:SetColor(Color(fog_color_r, fog_color_g, fog_color_b, col.a))
            elseif not GetConVar("dynamic_volumetric_ent_use_suncolor"):GetBool() then
                ply.dynamic_volumetric_ent:SetColor(col)
            end
        end
        local use_suncolor_checkbox = nil
        local use_mapfogcolor_checkbox = nil

        use_mapfogcolor_checkbox = vgui.Create("DCheckBoxLabel", panel)
        use_mapfogcolor_checkbox:SetText("Use Map Fog Color")
        --use_mapfogcolor_checkbox:SetConVar("dynamic_volumetric_ent_use_mapfogcolor") -- Due to source's shitty vgui bullshit, we have to do this manually

        if Color(fog_color_r, fog_color_g, fog_color_b) == Color(0,0,0) then
            use_mapfogcolor_checkbox:SetValue(false)
        else
            use_mapfogcolor_checkbox:SetValue(GetConVar("dynamic_volumetric_ent_use_mapfogcolor"):GetBool())
        end

        panel:AddItem(use_mapfogcolor_checkbox)

        function use_mapfogcolor_checkbox:OnChange(val)
            if not IsValid(ply.dynamic_volumetric_ent) then return end

            if val then
                if Color(fog_color_r, fog_color_g, fog_color_b) == Color(0,0,0) then
                    chat.AddText(Color(255,0,0), "Dynamic Volumetric Fog Warning", Color(255,255,255), ": There is no fog color on the map! The map fog color cannot be used!")
                    use_mapfogcolor_checkbox:SetValue(false)
                    GetConVar("dynamic_volumetric_ent_use_mapfogcolor"):SetBool(false)
                    return false
                end
                GetConVar("dynamic_volumetric_ent_use_mapfogcolor"):SetBool(true)
                ply.dynamic_volumetric_ent:SetColor(Color(fog_color_r, fog_color_g, fog_color_b, GetConVar("dynamic_volumetric_ent_color_a"):GetInt()))
                if use_suncolor_checkbox:GetChecked() then
                    GetConVar("dynamic_volumetric_ent_use_suncolor"):SetBool(false)
                    use_suncolor_checkbox:SetValue(false)
                end
            elseif not GetConVar("dynamic_volumetric_ent_use_suncolor"):GetBool() then
                ply.dynamic_volumetric_ent:SetColor(Color(GetConVar("dynamic_volumetric_ent_color_r"):GetInt(), GetConVar("dynamic_volumetric_ent_color_g"):GetInt(), GetConVar("dynamic_volumetric_ent_color_b"):GetInt(), GetConVar("dynamic_volumetric_ent_color_a"):GetInt()))
                GetConVar("dynamic_volumetric_ent_use_mapfogcolor"):SetBool(false)
            end
        end

        use_suncolor_checkbox = vgui.Create("DCheckBoxLabel", panel)
        use_suncolor_checkbox:SetText("Use Sun Color")
        --use_suncolor_checkbox:SetConVar("dynamic_volumetric_ent_use_suncolor") -- Due to source's shitty vgui bullshit, we have to do this manually

        if sun_color == Color(0,0,0,0) then
            GetConVar("dynamic_volumetric_ent_use_suncolor"):SetBool(false)
            use_suncolor_checkbox:SetValue(false)
        else
            use_suncolor_checkbox:SetValue(GetConVar("dynamic_volumetric_ent_use_suncolor"):GetBool())
        end

        panel:AddItem(use_suncolor_checkbox)

        function use_suncolor_checkbox:OnChange(val)
            if not IsValid(ply.dynamic_volumetric_ent) then return end

            if val then
                if sun_color == Color(0,0,0,0) then
                    chat.AddText(Color(255,0,0), "Dynamic Volumetric Fog Warning", Color(255,255,255), ": There is no sun entity on the map! The sun color cannot be used!")
                    GetConVar("dynamic_volumetric_ent_use_suncolor"):SetBool(false)
                    use_suncolor_checkbox:SetValue(false)
                    return false
                end
                GetConVar("dynamic_volumetric_ent_use_suncolor"):SetBool(true)
                ply.dynamic_volumetric_ent:SetColor(Color(sun_color.r, sun_color.g, sun_color.b, GetConVar("dynamic_volumetric_ent_color_a"):GetInt()))
                if use_mapfogcolor_checkbox:GetChecked() then
                    GetConVar("dynamic_volumetric_ent_use_mapfogcolor"):SetBool(false)
                    use_mapfogcolor_checkbox:SetValue(false)
                end
            elseif not GetConVar("dynamic_volumetric_ent_use_mapfogcolor"):GetBool() then
                ply.dynamic_volumetric_ent:SetColor(Color(GetConVar("dynamic_volumetric_ent_color_r"):GetInt(), GetConVar("dynamic_volumetric_ent_color_g"):GetInt(), GetConVar("dynamic_volumetric_ent_color_b"):GetInt(), GetConVar("dynamic_volumetric_ent_color_a"):GetInt()))
                GetConVar("dynamic_volumetric_ent_use_suncolor"):SetBool(false)
            end
        end

        local box_size_slider = vgui.Create("DNumSlider", panel)
        box_size_slider:SetText("Box Size")
        box_size_slider:SetMin(0)
        box_size_slider:SetMax(10000)
        box_size_slider:SetDecimals(0)
        box_size_slider:SetConVar("dynamic_volumetric_ent_boxsize")
        box_size_slider:SetValue(GetConVar("dynamic_volumetric_ent_boxsize"):GetInt())
        panel:AddItem(box_size_slider)

        function box_size_slider:OnValueChanged(val)
            if not IsValid(ply.dynamic_volumetric_ent) then return end
            ply.dynamic_volumetric_ent:Setsize_x(val)
            ply.dynamic_volumetric_ent:Setsize_y(val)
            ply.dynamic_volumetric_ent:Setsize_z(val)
        end

        local subdivision_slider = vgui.Create("DNumSlider", panel)
        subdivision_slider:SetText("Subdivisions")
        subdivision_slider:SetMin(0)
        subdivision_slider:SetMax(1000)
        subdivision_slider:SetDecimals(0)
        subdivision_slider:SetConVar("dynamic_volumetric_ent_subdivisions")
        subdivision_slider:SetValue(GetConVar("dynamic_volumetric_ent_subdivisions"):GetInt())
        panel:AddItem(subdivision_slider)

        function subdivision_slider:OnValueChanged(val)
            if not IsValid(ply.dynamic_volumetric_ent) then return end
            ply.dynamic_volumetric_ent:Setsubdivisions(val)
        end

        local blur_slider = vgui.Create("DNumSlider", panel)
        blur_slider:SetText("Blur")
        blur_slider:SetMin(0)
        blur_slider:SetMax(16)
        blur_slider:SetDecimals(0)
        blur_slider:SetConVar("dynamic_volumetric_ent_blur")
        blur_slider:SetValue(GetConVar("dynamic_volumetric_ent_blur"):GetInt())
        panel:AddItem(blur_slider)

        function blur_slider:OnValueChanged(val)
            if not IsValid(ply.dynamic_volumetric_ent) then return end
            ply.dynamic_volumetric_ent:Setblur(val)
        end
    end)
end)