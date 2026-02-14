if not DrGBase then return end

ENT.Base = "npc_drg_zaurzo_endof"
ENT.PrintName = 'Endo R "Blue"'
ENT.Category = "The Joy Of Creation"
ENT.Models = {"models/whynotboi/tjocsm/endor/endor.mdl"}

-- Custom variables for npc_drg_tjoc_base
ENT.JumpscareSound = 'tjocsm/endor.wav'
ENT.JumpscareAnimOffsetForward = 20

AddCSLuaFile()
DrGBase.AddNextbot(ENT)