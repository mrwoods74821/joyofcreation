if not DrGBase then return end

ENT.Base = "npc_drg_zaurzo_tjoc_base"
ENT.PrintName = 'Creation'
ENT.Category = "The Joy Of Creation"

ENT.SpawnHealth = 100000
ENT.Omniscient = false

ENT.Models = {"models/whynotboi/tjocsm/creation/creation.mdl"}
ENT.CollisionBounds = Vector(45, 45, 125)

ENT.Acceleration = 1000
ENT.Deceleration = 1000

ENT.ReachEnemyRange = 0
ENT.MeleeAttackRange = 30

ENT.WalkAnimation = "walk"
ENT.WalkAnimRate = 1
ENT.RunAnimation = "run"
ENT.RunAnimRate = 0.8
ENT.IdleAnimation = "idle1"
ENT.IdleAnimRate = 0

ENT.WalkSpeed = 100
ENT.RunSpeed = 300

-- Custom variables for npc_drg_tjoc_base
ENT.JumpscareSound = 'tjocsm/endob.wav'
ENT.JumpscareAnimation = 'jumpscare'

ENT.JumpscareAnimOffsetUp = -4
ENT.JumpscareAnimOffsetForward = 40

if SERVER then
    function ENT:CustomInitialize()
        self.DamageToleranceTillStun = 0
        self.IdleAnimation = 'idle' .. math.random(1, 6)
    end

    function ENT:OnTakeDamage(dmginfo)
        if self.Stun then return end
        
        local newTolerance = self.DamageToleranceTillStun + dmginfo:GetDamage()
        
        self.DamageToleranceTillStun = newTolerance

        if newTolerance >= 5000 then
            self.Stun = true
            self.DamageToleranceTillStun = 0

            self:CallInCoroutine(function()
                self:EmitSound('tjocsm/SFX_A_Creation_Scream.wav', 150)
                self:PlaySequenceAndMove('stun')

                self.Stun = false
            end)
        end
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