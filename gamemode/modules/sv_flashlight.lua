-- Server-side Flashlight Management for Multiplayer Support
JOC = JOC or {}

if SERVER then
    util.AddNetworkString("JOC_Flashlight_Toggle")

    local function CreateServerFlashlight(ply)
        if IsValid(ply.JOC_Flashlight) then ply.JOC_Flashlight:Remove() end

        local flashlight = ents.Create("env_projectedtexture")
        flashlight:SetParent(ply)
        
        -- Attach to head/eyes
        flashlight:SetLocalPos(Vector(0, 0, 64))
        flashlight:SetLocalAngles(Angle(0, 0, 0))
        
        flashlight:SetKeyValue("enableshadows", "1")
        flashlight:SetKeyValue("farz", "1024")
        flashlight:SetKeyValue("nearz", "4")
        flashlight:SetKeyValue("lightfov", tostring(JOC.Config.FlashlightFOV or 70))
        flashlight:SetKeyValue("lightcolor", "255 255 255 255")
        flashlight:SetKeyValue("brightness", tostring(JOC.Config.FlashlightBrightness or 2.5))
        flashlight:SetKeyValue("shadowquality", "1")
        
        flashlight:Spawn()
        flashlight:Input("SpotlightTexture", NULL, NULL, "effects/flashlight001")
        
        -- Hide from owner (they use their own cl_flashlight logic for zero latency)
        flashlight:SetPreventTransmit(ply, true)

        -- Default to OFF
        flashlight:Input("TurnOff")
        
        ply.JOC_Flashlight = flashlight
        return flashlight
    end

    function JOC.ToggleFlashlight(ply, state)
        if not IsValid(ply) then return end
        
        if not IsValid(ply.JOC_Flashlight) then
            CreateServerFlashlight(ply)
        end

        if state then
            ply.JOC_Flashlight:Input("TurnOn")
        else
            ply.JOC_Flashlight:Input("TurnOff")
        end
        
        ply:SetNWBool("JOC_Flashlight_Enabled", state)
    end

    -- Handle cleanup on death/disconnect
    hook.Add("PlayerDeath", "JOC_Flashlight_Cleanup", function(ply)
        if IsValid(ply.JOC_Flashlight) then
            ply.JOC_Flashlight:Input("TurnOff")
            ply:SetNWBool("JOC_Flashlight_Enabled", false)
        end
    end)
    
    hook.Add("PlayerDisconnected", "JOC_Flashlight_DC_Cleanup", function(ply)
        if IsValid(ply.JOC_Flashlight) then
            ply.JOC_Flashlight:Remove()
        end
    end)

    -- Sync flashlight orientation (Projected textures on server need manual angle updates if not parented to attachment)
    hook.Add("Think", "JOC_Flashlight_Think", function()
        for _, ply in ipairs(player.GetAll()) do
            if IsValid(ply.JOC_Flashlight) and ply:GetNWBool("JOC_Flashlight_Enabled") then
                -- Parented entities handle position, but eye angles need syncing for the "beam" 
                -- unless we use SetParentAttachment.
                local ang = ply:EyeAngles()
                ply.JOC_Flashlight:SetAngles(ang)
                ply.JOC_Flashlight:SetPos(ply:EyePos() + ang:Forward() * 10)
            end
        end
    end)
end
