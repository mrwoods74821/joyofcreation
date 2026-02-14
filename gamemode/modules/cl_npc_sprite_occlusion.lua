-- Client-side module to hide animatronic eye sprites when occluded by walls, doors, or props

-- Cache for sprite entities to avoid repeated GetChildren() calls
local spriteCache = {}

-- Update sprite visibility based on line-of-sight
local function UpdateSpriteVisibility()
    local ply = LocalPlayer()
    if not IsValid(ply) then return end
    
    local eyePos = ply:EyePos()
    
    -- Find all animatronic NPCs
    for _, npc in ipairs(ents.GetAll()) do
        if IsValid(npc) and npc:IsNPC() then
            local class = npc:GetClass()
            
            -- Only check our animatronics
            if string.find(class, "npc_drg_ignited_") then
                -- Distance check for performance
                local dist = eyePos:Distance(npc:GetPos())
                if dist > 2000 then continue end
                
                -- Get or cache sprite entities
                if not spriteCache[npc] then
                    spriteCache[npc] = {}
                    for _, child in ipairs(npc:GetChildren()) do
                        if child:GetClass() == "env_sprite" then
                            table.insert(spriteCache[npc], child)
                        end
                    end
                end
                
                -- Perform line-of-sight check
                -- Different animatronics use different attachment names:
                -- Freddy/Chica use "eyes", Bonnie/Foxy use "eye_l" and "eye_r"
                local eyeAttachment = npc:LookupAttachment("eyes")
                if not eyeAttachment or eyeAttachment == 0 then
                    eyeAttachment = npc:LookupAttachment("eye_l")
                end
                
                local targetPos = npc:GetPos() + Vector(0, 0, 70) -- Default eye height
                
                if eyeAttachment and eyeAttachment > 0 then
                    local attachData = npc:GetAttachment(eyeAttachment)
                    if attachData then
                        targetPos = attachData.Pos
                    end
                end
                
                -- Trace from player to animatronic eyes
                local trace = util.TraceLine({
                    start = eyePos,
                    endpos = targetPos,
                    mask = MASK_OPAQUE,
                    filter = {ply, npc}
                })
                
                -- Show sprites if visible, hide if occluded
                local isVisible = trace.Fraction >= 0.99
                
                for _, sprite in ipairs(spriteCache[npc]) do
                    if IsValid(sprite) then
                        if isVisible then
                            sprite:Fire("ShowSprite")
                        else
                            sprite:Fire("HideSprite")
                        end
                    end
                end
            end
        end
    end
    
    -- Clean up cache for removed NPCs
    for npc, _ in pairs(spriteCache) do
        if not IsValid(npc) then
            spriteCache[npc] = nil
        end
    end
end

-- Run visibility checks every frame
hook.Add("Think", "JOC_NPCSpriteOcclusion", UpdateSpriteVisibility)

print("[JOC] NPC Sprite Occlusion module loaded")
