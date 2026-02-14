if not DrGBase then return end

ENT.Base = "npc_drg_zaurzo_tjoc_base"
ENT.PrintName = 'Endo C "Mouth"'
ENT.Category = "The Joy Of Creation"

ENT.Models = {"models/whynotboi/tjocsm/endoc/endoc.mdl"}
ENT.Skins = {0}
ENT.ModelScale = 1
ENT.CollisionBounds = Vector(15, 10, 100)
ENT.BloodColor = BLOOD_COLOR_MECH
ENT.RagdollOnDeath = true

ENT.Omniscient = true
ENT.SpotDuration = 60

ENT.DefaultRelationship = D_HT

ENT.Acceleration = 6000
ENT.Deceleration = 0
ENT.JumpHeight = 50
ENT.StepHeight = 20
ENT.MaxYawRate = 0
ENT.DeathDropHeight = 0

ENT.ReachEnemyRange = 0
ENT.MeleeAttackRange = 30

ENT.WalkAnimation = "run"
ENT.WalkAnimRate = 1
ENT.RunAnimation = "run"
ENT.RunAnimRate = 1
ENT.IdleAnimation = "idle1"
ENT.IdleAnimRate = 0

ENT.WalkSpeed = 4000
ENT.RunSpeed = 4000

-- Custom variables for npc_drg_tjoc_base
ENT.StepSoundWalk = 'tjocsm/step/SFX_EndoStep_'
ENT.StepSoundRun = 'tjocsm/step/SFX_EndoStep_'

ENT.JumpscareSound = 'tjocsm/endoc.ogg'
ENT.JumpscareAnimationRate = 0.5

ENT.JumpscareAnimOffsetUp = 7
ENT.JumpscareAnimOffsetForward = 30 

if SERVER then
    function ENT:CustomInitialize()
        self:SetPlayersRelationship(D_HT)
        self:SetMaxYawRate(1e9)
    end

    local ai_disabled = GetConVar('ai_disabled')

    function ENT:CustomThink()
        local foundEntity = self.EndoFoundEntity

        if IsValid(foundEntity) then
            if foundEntity:IsPlayer() and not foundEntity:Alive() then
                self.EndoFoundEntity = nil
            end

            self:SetAIDisabled(false)
            self:SetSkin(0)

            return 
        else
            self:SetAIDisabled(true)
            self:SetSkin(1)
        end

        if ai_disabled:GetBool() then return end

        for k, ent in ipairs(ents.FindInSphere(self:WorldSpaceCenter(), 200)) do
            if isentity(ent) and (self:GetRelationship(ent) == D_HT) then
                self.EndoFoundEntity = ent

                break
            end
        end
    end

    function ENT:PostJumpscare()
        self:SetAIDisabled(true)
        self:SetSkin(1)

        self.EndoFoundEntity = nil
    end
else
    function ENT:CustomInitialize()
        self.PossessionViews[2] = {
            offset = Vector(15, 0, -10),
            distance = 0,
            eyepos = true
        }
    end
end

AddCSLuaFile()
DrGBase.AddNextbot(ENT)