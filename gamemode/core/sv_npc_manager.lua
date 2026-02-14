local function SpawnMenuNPC()
    local npcPos = JOC.Config.MenuNPCPos
    local npcAng = JOC.Config.MenuNPCAng
    
    local npcs = {
        "npc_drg_ignited_bonnie",
        "npc_drg_ignited_chica",
        "npc_drg_ignited_foxy",
        "npc_drg_ignited_freddy"
    }
    local randomNPC = npcs[ math.random( #npcs ) ]
    
    local ent = ents.Create( randomNPC )
    if IsValid( ent ) then
        -- Set flags BEFORE spawn to ensure CustomInitialize sees them
        ent.JOC_StartWithLight = true
        ent.DRG_NoAI = true 
        ent.NoAI = true
        
        -- Foxy specific: Mode 1 ensures light isn't auto-removed by his internal scripts
        -- We use NW2 variables for multiplayer sync
        if randomNPC == "npc_drg_ignited_foxy" then
            ent:SetNW2Float("Foxy_ChaseMode", 1)
        end
        
        ent:SetPos( npcPos )
        ent:SetAngles( npcAng )
        ent:Spawn()
        ent:Activate()
        
        -- AGGRESSIVE LOCKDOWN: Override core AI functions
        ent.Think = function() end
        ent.BehaveUpdate = function() end
        ent.RunBehaviour = function() end
        
        -- Physical Lockdown
        ent:SetMoveType( MOVETYPE_NONE )
        ent:SetNotSolid( true )
        ent:DrawShadow( false )
        
        -- Secondary verification for DRGBase custom hooks
        if ent.SetNoTarget then ent:SetNoTarget( true ) end
        if ent.SetState then ent:SetState( 3 ) end -- Idle
        
        -- Stop any current movement or pathing
        if ent.StopMoving then ent:StopMoving() end
        
        -- Ensure it stays grounded but doesn't interact
        ent:DropToFloor()
        
        -- Keep it clean in the background (Delayed force-enable)
        -- We loop this a few times to ensure it "sticks" in multiplayer
        for i=1, 5 do
            timer.Simple( i * 0.5, function()
                if IsValid( ent ) then
                    ent:SetMoveType( MOVETYPE_NONE )
                    ent:SetNotSolid( true )
                    
                    if randomNPC == "npc_drg_ignited_foxy" then
                        ent:SetNW2Float("Foxy_ChaseMode", 1)
                    end
                    
                    -- Force lights on for Menu NPCs
                    for _, child in ipairs(ent:GetChildren()) do
                        local class = child:GetClass()
                        if class == "env_projectedtexture" then
                            child:Input("TurnOn")
                            child:Input("SpotlightTexture", NULL, NULL, "effects/flashlight001")
                        elseif class == "env_sprite" then
                            child:Input("ShowSprite")
                            child:Fire("SetRenderColor", "255 255 255")
                        end
                    end
                end
            end )
        end
    end
end

hook.Add( "InitPostEntity", "JOC_SpawnMenuNPC", function()
    timer.Simple( 1, function()
        SpawnMenuNPC()
    end )
end )

function JOC.DespawnAllNPCs()
    print("[JOC] Despawning all gameplay NPCs...")
    for _, ent in ipairs(ents.GetAll()) do
        if IsValid(ent) then
            local class = ent:GetClass()
            if string.find(class, "npc_drg_ignited_") then
                -- Don't remove the main menu NPC
                if not ent.JOC_StartWithLight then
                    print("[JOC] Removing " .. class)
                    ent:Remove()
                end
            end
        end
    end
end
