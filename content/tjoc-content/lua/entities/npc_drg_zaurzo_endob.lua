if not DrGBase then return end

ENT.Base = "npc_drg_zaurzo_tjoc_base"
ENT.PrintName = 'Endo B "Angel"'
ENT.Category = "The Joy Of Creation"

ENT.Models = {"models/whynotboi/tjocsm/endob/endob.mdl"}
ENT.Skins = {0}
ENT.ModelScale = 1
ENT.CollisionBounds = Vector(15, 10, 100)
ENT.BloodColor = BLOOD_COLOR_MECH
ENT.RagdollOnDeath = true

ENT.Omniscient = true
ENT.SpotDuration = 60

ENT.Acceleration = 2000
ENT.Deceleration = 0
ENT.JumpHeight = 50
ENT.StepHeight = 20
ENT.MaxYawRate = 0
ENT.DeathDropHeight = 0

ENT.ReachEnemyRange = 0
ENT.MeleeAttackRange = 15

ENT.WalkAnimation = "idlefar1"
ENT.WalkAnimRate = 0
ENT.RunAnimation = "idlefar1"
ENT.RunAnimRate = 0
ENT.IdleAnimation = "idlefar1"
ENT.IdleAnimRate = 0
ENT.JumpAnimation = "idlefar1"
ENT.JumpAnimRate = 0

ENT.UseWalkframes = false
ENT.WalkSpeed = 0
ENT.RunSpeed = 0

ENT.EyeBone = "Head"
ENT.EyeOffset = Vector(10, 0, 16)
ENT.EyeAngle = Angle(0, 0, 0)
ENT.SightFOV = 150
ENT.SightRange = 1500000
ENT.MinLuminosity = 0
ENT.MaxLuminosity = 1
ENT.HearingCoefficient = 1

ENT.PossessionEnabled = true
ENT.PossessionPrompt = true
ENT.PossessionCrosshair = true
ENT.PossessionMovement = POSSESSION_MOVE_1DIR
ENT.PossessionViews = {
    {
        offset = Vector(0, 30, 20),
        distance = 100
    },
    {
        offset = Vector(25.5, 0, 2.5),
        distance = 0,
        eyepos = true
    }
}

ENT.PossessionBinds = {}

ENT.JumpscareSound = 'tjocsm/endob.wav'
ENT.JumpscareAnimationRate = 0.5

ENT.JumpscareAnimOffsetUp = 5

if SERVER then
    function ENT:CustomInitialize()
        self:SetPlayersRelationship(D_HT)

        self.Width = self:BoundingRadius() * 0.1
        self.wasBeingLookedAt = false
    end

    function ENT:IsBeingLookedAt()
        local players = player.GetHumans()
        local isBeingLookedAt = false

        for i = 1, #players do
            local ply = players[i]
            local tr = util.TraceLine{
                start = self:GetPos(),
                endpos = ply:WorldSpaceCenter(),
                mask = 1,
                filter = function(self)
                    return not self:IsNextBot() and not self:IsNPC()
                end
            }
            
            if tr.Fraction < 1 or tr.Fraction > 0.1 then
                local viewEntity = ply:GetViewEntity()

                if viewEntity:IsValid() then
                    local fov = ply:GetFOV()
                    local disp = (self:GetPos() - viewEntity:GetPos())
                    local dist = disp:Length()
                    local maxcos = math.abs(math.cos(math.acos(dist / math.sqrt(dist * dist + self.Width * self.Width)) + fov * (math.pi / 180)))
                    
                    if disp:GetNormalized():Dot(ply:EyeAngles():Forward()) > maxcos then
                        isBeingLookedAt = true
                        break
                    end
                end
            end
        end

        return isBeingLookedAt
    end

    function ENT:ChooseRandomPose()
        local ent = self:GetEnemy()

        if IsValid(ent) then
            local dist =  self:GetPos():DistToSqr(ent:GetPos()) / 10000

            if dist > 25 then
                return 'idlefar' .. math.random(1, 2)
            elseif dist > 10 then
                return 'idlemedium' .. math.random(1, 2)
            elseif dist > 0 then
                return 'idleclose' .. math.random(1, 3)
            end
        end
    end

    local ai_disabled = GetConVar('ai_disabled')

    function ENT:CustomThink()
        if ai_disabled:GetBool() then return end
        
        local enemy = self:GetEnemy()
        local wasBeingLookedAt = false

        self:SetMaxYawRate(0)
        --self:SetAIDisabled(true)

        self.WalkSpeed = 0
        self.RunSpeed = 0
        self.wasBeingLookedAt = false

        if IsValid(enemy) and enemy:IsPlayer() then
            if not self:IsBeingLookedAt() and enemy:Alive() then
                self:SetMaxYawRate(1e9)
                --self:SetAIDisabled(false)

                self.WalkSpeed = 20
                self.RunSpeed = 90

                if not self.wasBeingLookedAt then
                    local randomPose = self:ChooseRandomPose()

                    self.IdleAnimation = randomPose
                    self.WalkAnimation = randomPose
                    self.RunAnimation = randomPose

                    self.wasBeingLookedAt = true
                end
            end
        end
    end
    
    function ENT:OnContact(ent)
        if ent:IsPlayer() then
            self:Jumpscare(true, ent)
        end
    end
end

AddCSLuaFile()
DrGBase.AddNextbot(ENT)