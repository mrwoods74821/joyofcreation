matproxy.Add({
    name = "tjocr_ChicaEyes",
    init = function(self, mat, values)
        self.ResultVar = values.resultvar or "$color2"
    end,

    bind = function(self, mat, ent) -- Note for lorelius: You forgot to put mat, without it this matproxy does not apply
        if not IsValid(ent) then return end
        if not ent:IsNextBot() then return end
        if ent:GetClass() ~= "npc_drg_ignited_chica" then return end

        local fade = ent:GetNWFloat("ChicaEyeFade", 0)

        local r = 1
        local g = 1 - fade
        local b = 1 - fade

        mat:SetVector(self.ResultVar, Vector(r, g, b)) -- Note for lorelius: You were wrong here bro, it's not ent:SetVector, it's mat:SetVector, that's why it didn't work
    end
})

matproxy.Add({
    name = "tjocr_FoxyEyes",
    init = function(self, mat, values)
        self.ResultVar = values.resultvar or "$color2"
    end,

    bind = function(self, mat, ent) -- Note for lorelius: You forgot to put mat, without it this matproxy does not apply
        if not IsValid(ent) then return end
        if not ent:IsNextBot() then return end
        if ent:GetClass() ~= "npc_drg_ignited_foxy" then return end

        local mode = ent:GetNW2Float("Foxy_ChaseMode", 1) -- Default to Mode 1 (White) if uninitialized

        local r = 1
        local g = 1
        local b = 1 

        if mode >= 1.9 then -- Mode 2 (Red)
            r = 1
            g = 0
            b = 0
        elseif mode <= 0.1 then -- Explicitly black if value is 0 (optional, but keep it at white for safety)
            r = 1
            g = 1
            b = 1
        end

        mat:SetVector(self.ResultVar, Vector(r, g, b)) -- Note for lorelius: You were wrong here bro, it's not ent:SetVector, it's mat:SetVector, that's why it didn't work - note to self: i shouldn't code lol
    end
    
})