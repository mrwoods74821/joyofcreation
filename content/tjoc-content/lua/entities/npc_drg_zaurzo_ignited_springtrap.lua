if not DrGBase then return end

ENT.Base = "npc_drg_zaurzo_endor"
ENT.PrintName = 'Ignited Springtrap'
ENT.Category = "The Joy Of Creation"
ENT.Models = {"models/whynotboi/tjoche/ignitedspringtrap/ignitedspringtrap.mdl"}

ENT.SpawnHealth = 5000
ENT.Omniscient = false

ENT.Acceleration = 1000
ENT.Deceleration = 1000

ENT.WalkSpeed = 34
ENT.RunSpeed = 142

ENT.IdleAnimation = 'idle1'
ENT.IdleAnimRate = 1
ENT.WalkAnimation = 'walk1'
ENT.WalkAnimRate = 1
ENT.RunAnimation = 'walk2'
ENT.RunAnimRate = 2

ENT.LightOffsetForward = 15

-- Custom variables for npc_drg_tjoc_base
ENT.StepSoundWalk = 'tjocsm/step/SFX_SpringStep_'
ENT.StepSoundRun = 'tjocsm/step/SFX_SpringRunStep_'
ENT.JumpscareSound = 'tjocsm/ign_springtrap.wav'

ENT.JumpscareAnimation = 6
ENT.JumpscareAnimOffsetForward = 20
ENT.JumpscareAnimationRate = 1

ENT.EnableRunPauses = false

AddCSLuaFile()
DrGBase.AddNextbot(ENT)