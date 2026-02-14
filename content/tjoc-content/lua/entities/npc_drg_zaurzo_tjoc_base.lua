ENT.PrintName = 'TJOCSM Base'
ENT.Base = 'drgbase_nextbot'

ENT.SpawnHealth = 10000

ENT.BloodColor = BLOOD_COLOR_MECH
ENT.RagdollOnDeath = true

ENT.Omniscient = true
ENT.SpotDuration = 60

ENT.StepSoundWalk = 'tjocsm/step/SFX_RoboStep'
ENT.StepSoundRun = 'tjocsm/step/SFX_RoboStep'

ENT.JumpscareSound = 'tjocsm/XSCREAM_C.wav'
ENT.JumpscareAnimation = 'jumpscare1'

ENT.JumpscareDuration = 1
ENT.JumpscareAnimationRate = 1
ENT.JumpscareAnimOffsetUp = 4
ENT.JumpscareAnimOffsetForward = 25 

ENT.Factions = {'TJOCSM_FALLEN'}
ENT.DefaultRelationship = D_HT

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
        offset = Vector(4, 0, -5.5),
        distance = 0,
        eyepos = true
    }
}

ENT.PossessionBinds = {
    [IN_ATTACK] = {{
        onkeypressed = function(self)
            for k, ent in ipairs(ents.FindInSphere(self:GetPos(), self.MeleeAttackRange + 300)) do
                if (ent ~= self and ent ~= self:GetPossessor()) and (isentity(ent) and ent:IsValid()) and (ent:IsNPC() or ent:IsPlayer() or ent:IsNextBot()) then
                    self:Jumpscare(true, ent)
                    
                    self.TJOCPossessorPick = ent
                end
            end
        end,
    }},
}

if SERVER then
    AddCSLuaFile()

    local ai_disabled = GetConVar('ai_disabled')

    function ENT:_BaseInitialize()
        self:SetMaxYawRate(500)
        
        if self.EnableRunPauses then
            self.NextRunPause = CurTime() + 1
            
            local idleCount = 0

            for k, name in ipairs(self:GetSequenceList()) do
                if string.sub(name, 1, 4) == 'idle' then
                    idleCount = idleCount + 1
                end
            end

            self.IdleAnimCount = idleCount
        end
    end

    function ENT:_BaseThink()
        local enemy = self.IsJumpscaring

        if (self.IsJumpscaring and self.JumpscareEnd) and CurTime() > self.JumpscareEnd then
            if IsValid(enemy) then
                enemy:TakeDamage(1e9 * 1e9, self)

                if enemy:IsPlayer() then
                    if enemy:Alive() then
                        enemy:Kill()
                    end

                    enemy:Freeze(false)
                    enemy:RemoveFlags(FL_NOTARGET)
                end

                enemy.TJOC_IsBeingJumpscared = nil
            end

            self:Jumpscare(false, enemy)
            self:PostJumpscare(enemy)
        end

        if IsValid(enemy) and not ai_disabled:GetBool() then
            if self.EnableRunPauses and CurTime() > self.NextRunPause then
                local randomPose = 'idle' .. math.random(self.IdleAnimCount)
                
                local originalRunSpeed = self.RunSpeed
                local originalIdle = self.IdleAnimation
                local originalRun = self.RunAnimation

                self.NextRunPause = CurTime() + 1.2
                self.IdleAnimation = randomPose
                self.RunAnimation = randomPose
                self.RunSpeed = 0

                self:Timer(0.2, function()
                    self.IdleAnimation = originalIdle
                    self.RunAnimation = originalRun
                    self.RunSpeed = originalRunSpeed
                end)
            end
        end
    end

    function ENT:Jumpscare(value, ent)
        if not self:IsPossessed() and ai_disabled:GetBool() then return end
        
        if not value then
            if IsValid(ent) then 
                if ent:IsPlayer() then
                    net.DrG_Send('tjocsm_jumpscare', self, true, ent)

                    ent:RemoveFlags(FL_NOTARGET)
                    ent:Freeze(false)
                end

                ent.TJOC_IsBeingJumpscared = nil
            end

            self.IsJumpscaring = nil
            self.JumpscareEnd = 0
        elseif not self.IsJumpscaring then
            if ent.TJOC_IsBeingJumpscared then return end
            
            self:FaceInstant(ent)
            self:EmitSound(self.JumpscareSound)
            
            self:CallInCoroutine(function()
                local anim = self.JumpscareAnimation 

                if isnumber(anim) then
                    anim = 'jumpscare' .. math.random(anim)
                end

                self:PlaySequenceAndMove(anim, self.JumpscareAnimationRate)
            end)

            if ent:IsPlayer() then
                net.DrG_Send('tjocsm_jumpscare', self, false, ent, self:LookupBone('head'))

                ent:AddFlags(FL_NOTARGET)
                ent:StripWeapons()
                ent:Freeze(true)
            end

            ent:EmitSound(self.JumpscareSound)

            ent.TJOC_IsBeingJumpscared = true

            self.IsJumpscaring = ent
            self.JumpscareEnd = CurTime() + self.JumpscareDuration
        end
    end

    function ENT:OnRemove()
        local ent = self.IsJumpscaring

        if IsValid(ent) then
            if ent:IsPlayer() then
                if ent:Alive() then
                    ent:Kill()
                end

                ent:Freeze(false)
                ent:RemoveFlags(FL_NOTARGET)
            else
                ent:TakeDamage(1e9 * 1e9)
            end

            ent.TJOC_IsBeingJumpscared = nil

            self:PostJumpscare(ent)
        end

        self:StopSound(self.JumpscareSound)
    end

    function ENT:HandleAnimEvent(event, dur, cycle, eventType, name)
        if name == 'step' then
            if self:IsRunning() then
                self:EmitSound(self.StepSoundRun .. math.random(3) .. '.wav')
            else
                self:EmitSound(self.StepSoundWalk .. math.random(3) .. '.wav')
            end
        end
    end

    function ENT:OnMeleeAttack(enemy)
        self:Jumpscare(true, enemy)
    end

    function ENT:PostJumpscare()
    end
end