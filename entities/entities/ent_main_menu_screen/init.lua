AddCSLuaFile( "cl_init.lua" )
AddCSLuaFile( "shared.lua" )

include( "shared.lua" )

function ENT:Initialize()
    self:SetModel( "models/props_lab/monitor01a.mdl" ) -- Placeholder model
    self:PhysicsInit( SOLID_VPHYSICS )
    self:SetMoveType( MOVETYPE_VPHYSICS )
    self:SetSolid( SOLID_VPHYSICS )
    
    local phys = self:GetPhysicsObject()
    if ( IsValid( phys ) ) then
        phys:Wake()
    end
end

function ENT:Use( activator, caller )
    -- Interaction logic if needed, but UI is usually clicked via mouse input in 3D2D
end
