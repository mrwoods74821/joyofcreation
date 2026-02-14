if not DrGBase then return end

ENT.Base = "npc_drg_zaurzo_tjoc_base"
ENT.PrintName = 'Endo F "Red"'
ENT.Category = "The Joy Of Creation"

ENT.Models = {"models/whynotboi/tjocsm/endof/endof.mdl"}
ENT.Skins = {0}
ENT.ModelScale = 1
ENT.CollisionBounds = Vector(15, 10, 100)
ENT.BloodColor = BLOOD_COLOR_MECH
ENT.RagdollOnDeath = true

ENT.Omniscient = true
ENT.SpotDuration = 60

ENT.Acceleration = 20000
ENT.Deceleration = 0
ENT.JumpHeight = 50
ENT.StepHeight = 20
ENT.MaxYawRate = 0
ENT.DeathDropHeight = 0

ENT.ReachEnemyRange = 0
ENT.MeleeAttackRange = 30

ENT.WalkAnimation = "run"
ENT.WalkAnimRate = 0.1
ENT.RunAnimation = "run"
ENT.RunAnimRate = 1
ENT.IdleAnimation = "idle1"
ENT.IdleAnimRate = 0
ENT.JumpAnimation = "idlefar1"
ENT.JumpAnimRate = 0

ENT.UseWalkframes = false
ENT.WalkSpeed = 40
ENT.RunSpeed = 2000

ENT.LightOffsetForward = 12

-- Custom variables for npc_drg_tjoc_base
ENT.StepSoundWalk = 'tjocsm/step/SFX_EndoStep_'
ENT.StepSoundRun = 'tjocsm/step/SFX_EndoStep_'

ENT.JumpscareSound = 'tjocsm/endof.wav'
ENT.JumpscareAnimationRate = 0.5

ENT.JumpscareAnimOffsetUp = 7
ENT.JumpscareAnimOffsetForward = 22

ENT.EnableRunPauses = true

if SERVER then
    local noEyelight = CreateConVar('tjoc_zaurzo_noeyelight', 0, FCVAR_ARCHIVE)

    function ENT:CustomInitialize()
        if noEyelight:GetBool() then return end
        
        self:SetPlayersRelationship(D_HT)
        self:SetMaxYawRate(1e9)

        local light = ents.Create("beam_spotlight")
        if not light:IsValid() then return end

        light:SetKeyValue("brightness", 8)
        light:SetKeyValue("distance", 300)
        light:SetPos(self:GetPos() + (self:GetForward() * self.LightOffsetForward) + (self:GetUp() * 92))
        light:SetAngles(self:GetAngles())
        light:Fire("Color", "204 000 000")
        light:SetParent(self)
        light:Spawn()
        light:Activate()
        light:Fire("LightOn")

        self:DeleteOnRemove(light)
    end
end

--[[
if CLIENT then
    function ENT:CustomInitialize()
        local eyelight = ProjectedTexture()

        eyelight:SetTexture("effects/flashlight001")
        eyelight:SetFarZ(500)

        self.eyelight = eyelight
    end

    function ENT:CustomDraw()
        local eyelight = self.eyelight

        if IsValid(eyelight) then
            local head = self:GetAttachment(2)

            eyelight:SetPos(head.Pos)
            eyelight:SetAngles(head.Ang - Angle(0, 180, 0))
            eyelight:Update()
        end
    end

    function ENT:OnRemove()
        local eyelight = self.eyelight

        timer.Simple(0, function()
            if not IsValid(self) and IsValid(eyelight) then
                eyelight:Remove()
            end
        end)
    end
end]]

AddCSLuaFile()
DrGBase.AddNextbot(ENT)