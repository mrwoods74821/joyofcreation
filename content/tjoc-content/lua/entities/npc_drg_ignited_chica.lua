if not DrGBase then return end -- return if DrGBase isn't installed
ENT.Base = "drgbase_nextbot" -- DO NOT TOUCH (obviously)

-- Misc --
ENT.PrintName = "Ignited Chica"
ENT.Category = "Tjoc:R Nexbots"
ENT.Models = {"models/higgory/tjocr/chica/ichica.mdl"}
ENT.Skins = {0}
ENT.ModelScale = 1.22
ENT.CollisionBounds = Vector(10, 10, 79)
ENT.BloodColor = BLOOD_COLOR_MECH
ENT.RagdollOnDeath = true

-- Stats --
ENT.SpawnHealth = 1e9
ENT.HealthRegen = 0
ENT.MinPhysDamage = 0
ENT.MinFallDamage = 0

-- Sounds --
ENT.OnSpawnSounds = {}
ENT.OnIdleSounds = {}
ENT.IdleSoundDelay = 8
ENT.ClientIdleSounds = false
ENT.OnDamageSounds = {}
ENT.DamageSoundDelay = 0.25
ENT.OnDeathSounds = {}
ENT.OnDownedSounds = {}
ENT.Footsteps = {}

-- AI --
ENT.Omniscient = false
ENT.SpotDuration = 30
ENT.RangeAttackRange = 0
ENT.MeleeAttackRange = 50
ENT.ReachEnemyRange = 50
ENT.AvoidEnemyRange = 0

-- Relationships --
ENT.Factions = {"FACTION_TJOC"}
ENT.DefaultRelationship = D_HT
ENT.AllyDamageTolerance = 0.33
ENT.AfraidDamageTolerance = 0.33
ENT.NeutralDamageTolerance = 0.33

-- Locomotion --
ENT.Acceleration = 1000
ENT.Deceleration = 1000
ENT.JumpHeight = 50
ENT.StepHeight = 20
ENT.MaxYawRate = 250
ENT.DeathDropHeight = 200

-- Animations --
ENT.WalkAnimation = "walk"
ENT.WalkAnimRate = 1
ENT.RunAnimation = "run2"
ENT.RunAnimRate = 1
ENT.IdleAnimation = "idle"
ENT.IdleAnimRate = 1
ENT.JumpAnimation = "idle"
ENT.JumpAnimRate = 1

-- Movements --
ENT.UseWalkframes = false
ENT.WalkSpeed = 67
ENT.RunSpeed = 700

-- Climbing --
ENT.ClimbLedges = false
ENT.ClimbLedgesMaxHeight = math.huge
ENT.ClimbLedgesMinHeight = 0
ENT.LedgeDetectionDistance = 20
ENT.ClimbProps = false
ENT.ClimbLadders = false
ENT.ClimbLaddersUp = true
ENT.LaddersUpDistance = 20
ENT.ClimbLaddersUpMaxHeight = math.huge
ENT.ClimbLaddersUpMinHeight = 0
ENT.ClimbLaddersDown = false
ENT.LaddersDownDistance = 20
ENT.ClimbLaddersDownMaxHeight = math.huge
ENT.ClimbLaddersDownMinHeight = 0
ENT.ClimbSpeed = 60
ENT.ClimbUpAnimation = ACT_CLIMB_UP
ENT.ClimbDownAnimation = ACT_CLIMB_DOWN
ENT.ClimbAnimRate = 1
ENT.ClimbOffset = Vector(0, 0, 0)

-- Detection --
ENT.EyeBone = ""
ENT.EyeOffset = Vector(0, 0, 0)
ENT.EyeAngle = Angle(0, 0, 0)
ENT.SightFOV = 150
ENT.SightRange = 15000
ENT.MinLuminosity = 0
ENT.MaxLuminosity = 1
ENT.HearingCoefficient = 1

-- Weapons --
ENT.UseWeapons = false
ENT.Weapons = {}
ENT.WeaponAccuracy = 1
ENT.WeaponAttachment = "Anim_Attachment_RH"
ENT.DropWeaponOnDeath = false
ENT.AcceptPlayerWeapons = true

-- Possession --
ENT.PossessionEnabled = true
ENT.PossessionPrompt = true
ENT.PossessionCrosshair = false
ENT.PossessionMovement = POSSESSION_MOVE_1DIR
ENT.PossessionViews = {}
ENT.PossessionBinds = {
  [IN_ATTACK] = {{
    coroutine = true,
    onkeydown = function(self)

		local radius = 50
		local selfPos = self:GetPos()
		local nearest = nil
		local nearestDistSqr = radius * radius
    	for _, ent in ipairs(ents.FindInSphere(selfPos, radius)) do
			if IsValid(ent) && ent ~= self then
				if (ent:IsPlayer() && !ent:DrG_IsPossessing()) || ent:IsNPC() then
					local d2 = ent:GetPos():DistToSqr(selfPos)
					if d2 <= nearestDistSqr then
					nearest = ent
					nearestDistSqr = d2
					end
				end
			end
      	end
		if IsValid(nearest) then
			self:JumpscareEntity(nearest)
		end

    end

  }}
}

if SERVER then

    -- Note for lorelius: i organized the code cuz my eyes hurt a little when looking at it and I couldn't program shit lol 
    -- Note for lynch: enjoy my spaghetti code hahaha  -- fuck
    util.AddNetworkString("tjocr_ChicaScreenShake") -- The screenshake thing, we need a networkstring for that

    function ENT:JumpscareEntity(entity)

        self.entity = entity
        if entity:IsPlayer() then
            entity:StripWeapons()
            entity:Freeze(true)
            entity:AddFlags(FL_NOTARGET)
            net.Start("tjocrjumpscares")
            net.WriteEntity(self)
            net.Send(entity)
        end
        self:EmitSound("tjoc/XSCREAM2.ogg", 120)
        self:SetNWFloat("ChicaEyeFade", 1)
        if IsValid(self.FL_ENT) then self.FL_ENT:SetKeyValue("lightcolor", "255 0 0 255") end
        if IsValid(self.DL_ENT) then self.DL_ENT:SetKeyValue("_light", "255 0 0 255") end
        
        self:PlaySequenceAndWait("jumpscare", 1)
        if !IsValid(self.entity) then return end
        if self.entity:IsPlayer() then
		    self.entity:ScreenFade( SCREENFADE.IN, Color( 0, 0, 0, 255 ), 12, 3 )
            self.entity:Kill(self)
            self.entity:RemoveFlags(FL_NOTARGET)
            self.entity:Freeze(false)
            self.entity:SetNWBool("calc_view_rakewnb", false)
        elseif self.entity:IsNPC() then
            self.entity:TakeDamage(99999999999, self)
        elseif self.entity:IsNextBot() then
            self.entity:Kill(self)
        end
        self.entity = nil
        self:SetNWFloat("ChicaEyeFade", 0)
        if IsValid(self.FL_ENT) then self.FL_ENT:SetKeyValue("lightcolor", "255 255 255 255") end
        if IsValid(self.DL_ENT) then self.DL_ENT:SetKeyValue("_light", "255 255 255 255") end
    end

    function ENT:CustomInitialize()
	
		-- Enable lights by default
		self.JOC_StartWithLight = true

        self.ScreenShakeIntensity = {}
        self.LookTimer = 0
        self.PissedOffTriggered = false
        self:EnableGodMode(self)
        self:SetPlayersRelationship(D_HT)
        self.Width = self:BoundingRadius() * 0.1
        self.wasBeingLookedAt = false
        if SERVER then
            --[[local fl = ents.Create("env_projectedtexture")
            if IsValid(fl) then
                fl:SetParent(self)
                fl:SetLocalPos(Vector(25, 0, 90))
                fl:SetLocalAngles(Angle(0, 0, 0))
                
                local startOn = self.JOC_StartWithLight and "1" or "0"
                fl:SetKeyValue("enabled", startOn)
                fl:SetKeyValue("farz", "350")
                fl:SetKeyValue("nearz", "5")
                fl:SetKeyValue("lightfov", "60")
                fl:SetKeyValue("enableshadows", "0")
                fl:SetKeyValue("brightness", "1")
                fl:Spawn()
                
                if self.JOC_StartWithLight then
                    fl:Input("TurnOn")
                else
                    fl:Input("TurnOff")
                end
                --fl:Input("SpotlightTexture", NULL, NULL, "effects/flashlight001")
                self.FL_ENT = fl]]

                -- Dynamic light for ambient illumination
                local dl = ents.Create("light_dynamic")
                if IsValid(dl) then
                    dl:SetParent(self)
                    dl:SetLocalPos(Vector(25, 0, 90))
                    dl:SetKeyValue("_light", "255 255 255 255")
                    dl:SetKeyValue("brightness", "0.05")
                    dl:SetKeyValue("distance", "100")
                    dl:SetKeyValue("style", "0")
                    dl:Spawn()
                    if !self.JOC_StartWithLight then dl:Input("TurnOff") end
                    self.DL_ENT = dl
                end
            --end

        end
        self:CallOnRemove("undojumpscare", function(ent)
            if IsValid(ent.FL_ENT) then
                ent.FL_ENT:Remove()
            end
            if IsValid(self.entity) and self.entity:IsPlayer() then 
                self.entity:Kill(self)
                self.entity:StopSound("tjoc/foxy/jumpscare/SFX_OfficeFoxy_JS_generic.wav")
                self.entity:Freeze(false)
                self.entity:RemoveFlags(FL_NOTARGET)
            end
        end)

    end

    function ENT:CustomThink()

        for k, ball in pairs(ents.FindInSphere(self:LocalToWorld(Vector(0,0,75)), 50)) do
            if IsValid(ball) then
            if ball:GetClass() == "prop_door_rotating" then ball:Fire("open") end
            if ball:GetClass() == "func_door_rotating" then ball:Fire("open") end
            if ball:GetClass() == "func_door" then ball:Fire("open") end
            end
        end
        if self:IsStuck() && self:GetCooldown("Next_Unstuck") == 0 then
            self:SetCooldown("Next_Unstuck", math.Rand(1, 3))
            local oldPos = self:GetPos()
            self:SetPos(self:DrG_RandomPos(124, 256))
        end
        for _, ent in ipairs(ents.FindInSphere(self:GetPos(), 115)) do
			if IsValid(ent) && ent:IsPlayer() && self:Visible(ent) && !GetConVar("ai_ignoreplayers"):GetBool() && !ent:IsFlagSet(FL_NOTARGET) then
				self:SetEnemy(ent)
			end
		end
		if IsValid(self:GetEnemy()) then
			local enemy = self:GetEnemy()
			if !self:Visible(enemy) then
				if !self._LostSightTimer then
					self._LostSightTimer = CurTime() + math.Rand(5, 8)
				end
				if CurTime() > self._LostSightTimer then
					if math.random( 3 ) == 1 then
						self._LastKnownPos = enemy:DrG_RandomPos(100, 240)
					elseif math.random( 3 ) == 2 then
						self._LastKnownPos = enemy:DrG_RandomPos(320, 740)
					elseif math.random( 3 ) == 3 then
						self._LastKnownPos = enemy:GetPos()
					end
					if self._LastKnownPos then
						local pos = self._LastKnownPos
						self:SetEnemy(nil)
						self:LoseEntity(enemy)
						self._LostSightTimer = nil
						self._InvestigatePos = self._LastKnownPos
						self.IsInvestigating = true
					end
				end
			else
				self._LostSightTimer = nil
				self._InvestigatePos = nil
				self.IsInvestigating = false
			end
		else
			self._LostSightTimer = nil
			self._InvestigatePos = nil
			self.IsInvestigating = false
		end
		if self.IsInvestigating && self._InvestigatePos then
			self:AddPatrolPos(self._InvestigatePos, true)
			timer.Simple(math.Rand(10, 17), function()
				if IsValid(self) then
					self:ClearPatrols()
				end	
			end)
		end    
        if self.entity then
            local cam = self:GetAttachment(self:LookupAttachment("camera"))
            if IsValid(self.entity) then
                if self.entity:IsPlayer() then
                    if !self.entity:Alive() then
                        local ply = self.entity
                        ply:Freeze(false)
                        ply:RemoveFlags(FL_NOTARGET)
                        self.entity = nil
                        return
                    end
                end
            else
                self.entity:SetPos(cam.Pos - self.entity:GetForward() * 0 - Vector(0, 0, 0))
            end
        end

    end


    function ENT:PissedOff()
        
		self:EmitSound("tjoc/SFX_PigMAD.ogg", 90, 100)
        self.IsPissedOff = true
        self.IdleAnimation = "idle"
        self.WalkAnimation = "run2"
        self.RunAnimation = "run2"		
        self:SetMaxYawRate(230)
        self.WalkSpeed = 700
        self.RunSpeed = 700

    end

    function ENT:IsBeingLookedAtBy(ply)

        if !IsValid(ply) then return false end
        local tr = util.TraceLine{
            start = self:GetPos(),
            endpos = ply:WorldSpaceCenter(),
            mask = MASK_VISIBLE_AND_NPCS,
            filter = function(ent) return ent ~= ply end
        }
        if tr.Entity ~= self then return false end
        local viewEntity = ply:GetViewEntity()
        if !IsValid(viewEntity) then return false end
        local fov = ply:GetFOV()
        local disp = (self:GetPos() - viewEntity:GetPos())
        local dist = disp:Length()
        local maxcos = math.abs(math.cos(math.acos(dist / math.sqrt(dist * dist + self.Width * self.Width)) + fov * (math.pi / 180)))
        return disp:GetNormalized():Dot(ply:EyeAngles():Forward()) > maxcos

    end

    function ENT:IsBeingLookedAt()

        local players = player.GetHumans()
        local isBeingLookedAt = false
        local enemy = self:GetEnemy()
        if !IsValid(enemy) || !enemy:IsPlayer() then return false end
        if enemy:IsPlayer() && enemy:DrG_IsPossessing() then return false end
        if enemy:IsFlagSet(FL_NOTARGET) then return false end
        for i = 1, #players do
            local ply = players[i]
            local tr = util.TraceLine{
                start = self:GetPos(),
                endpos = ply:WorldSpaceCenter(),
                mask = 1,
                filter = function(self)
                    return !self:IsNextBot() && !self:IsNPC()
                end
            }
            if tr.Fraction < 1 or tr.Fraction > 0.1 then
                local viewEntity = ply:GetViewEntity()
                if viewEntity:IsValid() then
                    local fov = ply:GetFOV()
                    local disp = (self:GetPos() - viewEntity:GetPos())
                    local dist = disp:Length()
                    local maxcos = math.abs(math.cos(math.acos(dist / math.sqrt(dist * dist + self.Width * self.Width)) + fov * (math.pi / 180)))                 
                    if self:Visible(ply) && disp:GetNormalized():Dot(ply:EyeAngles():Forward()) > maxcos then
                        isBeingLookedAt = true
                        break
                    end
                end
            end
        end
        return isBeingLookedAt

    end

    function ENT:HandleAnimEvent(a,b,c,d,e)
        if e == "step" then
            self:StepSFX(68)
        end
    end
	
    function ENT:StepSFX(vol)
        self:EmitSound("tjoc/sfx_robostepfoxy" .. math.random(1,3) .. ".ogg")	
    end 

 	 -- These hooks are called when the nextbot has an enemy (inside the coroutine)

    function ENT:OnMeleeAttack(enemy)
	    self:JumpscareEntity(enemy)       
    end

	function ENT:OnRangeAttack(enemy) end
	function ENT:OnChaseEnemy(enemy) end
	function ENT:OnAvoidEnemy(enemy) end
  	-- These hooks are called while the nextbot is patrolling (inside the coroutine)
	function ENT:OnReachedPatrol(pos)
		self:Wait(math.Rand(3, 8))
	end 
	function ENT:OnPatrolUnreachable(pos) end
	function ENT:OnPatrolling(pos) end
  	-- These hooks are called when the current enemy changes (outside the coroutine)
    function ENT:OnNewEnemy(enemy)
    end   
  	function ENT:OnEnemyChange(oldEnemy, newEnemy) end
    function ENT:OnLastEnemy(enemy)
        self.IsPissedOff = false
        self.PissedOffTriggered = false
        self.LookTimer = 0

        self.IdleAnimation = "idle"
        self.WalkAnimation = "walk"
        self.RunAnimation = "walk"

        self:SetMaxYawRate(0)
        self.WalkSpeed = 0
        self.RunSpeed = 0      
    end
  	-- Those hooks are called inside the coroutine
	function ENT:OnSpawn()
	end
	function ENT:OnIdle()
		if !self.IsInvestigating && !self._InvestigatePos then
    		self:AddPatrolPos(self:DrG_RandomPos(800, 2000))
		end
  	end
  	-- Called outside the coroutine
	function ENT:OnTakeDamage(dmg, hitgroup)
		self:SpotEntity(dmg:GetAttacker())
	end
	function ENT:OnFatalDamage(dmg, hitgroup)
	end	
  	-- Called inside the coroutine
  	function ENT:OnTookDamage(dmg, hitgroup) end
 	function ENT:OnDeath(dmg, hitgroup)  
  	end
    function ENT:OnRemove(dmg, hitgroup)   
  	end
  	function ENT:OnDowned(dmg, hitgroup) end
else
  	function ENT:CustomInitialize() end
  	function ENT:CustomThink() end
  	function ENT:CustomDraw() end
end

-- DO NOT TOUCH --
AddCSLuaFile()
DrGBase.AddNextbot(ENT)