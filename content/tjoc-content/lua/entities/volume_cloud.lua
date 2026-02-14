AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_anim"

ENT.Category     = "Volumetrics"
ENT.PrintName    = "Volume Cloud"
ENT.Author       = "Mee"
ENT.Purpose      = ""
ENT.Instructions = ""
ENT.Spawnable    = true
ENT.Editable = true

function ENT:SetupDataTables()
    -- I want sliders, meaning I need to seperate the vector into 3 floats
    self:NetworkVar("Float", 0, "size_x", {KeyName = "sizex", Edit = {type = "Float", order = 1, min = 1, max = 10000}})
    self:NetworkVar("Float", 1, "size_y", {KeyName = "sizey", Edit = {type = "Float", order = 2, min = 1, max = 10000}})
    self:NetworkVar("Float", 2, "size_z", {KeyName = "sizez", Edit = {type = "Float", order = 3, min = 1, max = 10000}})

    self:NetworkVar("Int", 0, "subdivisions", {KeyName = "subdivisions", Edit = {type = "Int", order = 4, min = 10, max = 1000}})
    self:NetworkVar("Int", 1, "blur", {KeyName = "blur", Edit = {type = "Int", order = 5, min = 0, max = 16}})
    self:NetworkVar("Vector", 0, "cloud_color", {KeyName = "color_internal", Edit = {type = "VectorColor", order = 6}})
    self:NetworkVar("Bool", 0, "environment_fog", {KeyName = "environment_fog", Edit = {type = "Bool", order = 7}})
    self:NetworkVar("Bool", 1, "effect_ring", {KeyName = "effect_ring", Edit = {type = "Bool", order = 8}})

    if SERVER then 
        self:NetworkVarNotify("cloud_color", function(ent, _, _, new)
            ent:SetColor(Color(new[1] * 255, new[2] * 255, new[3] * 255, 255))
        end)
    else-- client

        -- convert from crappy floats to vector
        self:NetworkVarNotify("size_x", function(ent, _, _, new) ent:RegenerateMesh(Vector(new, ent:Getsize_y(), ent:Getsize_z()), ent:Getsubdivisions()) end)
        self:NetworkVarNotify("size_y", function(ent, _, _, new) ent:RegenerateMesh(Vector(ent:Getsize_x(), new, ent:Getsize_z()), ent:Getsubdivisions()) end)
        self:NetworkVarNotify("size_z", function(ent, _, _, new) ent:RegenerateMesh(Vector(ent:Getsize_x(), ent:Getsize_y(), new), ent:Getsubdivisions()) end)

        self:NetworkVarNotify("subdivisions", function(ent, _, _, new)
            ent:RegenerateMesh(Vector(ent:Getsize_x(), ent:Getsize_y(), ent:Getsize_z()), new)
        end)

        self:RegenerateMesh(Vector(self:Getsize_x(), self:Getsize_y(), self:Getsize_z()), self:Getsubdivisions())
    end
end

function ENT:RegenerateMesh(size, subdivisions)
    if self.RENDER_MESH then 
        self.RENDER_MESH:Destroy()
    end

    local size_subdivided = size / subdivisions
    local offset = 0.5 * size

    self.RENDER_MESH = Mesh()
    mesh.Begin(self.RENDER_MESH, MATERIAL_QUADS, (subdivisions + 1) * 2 * 3) -- 2 = number of quads per plane, 3 = number of axis (x,y,z)
        for i = 0, subdivisions do
            -- x
            mesh.QuadEasy(Vector(i * size_subdivided[1] - offset[1], 0, 0), Vector(1, 0, 0), size[2], size[3])
            mesh.QuadEasy(Vector(i * size_subdivided[1] - offset[1], 0, 0), Vector(-1, 0, 0), size[2], size[3])

            -- y
            mesh.QuadEasy(Vector(0, i * size_subdivided[2] - offset[2], 0), Vector(0, 1, 0), size[1], size[3])
            mesh.QuadEasy(Vector(0, i * size_subdivided[2] - offset[2], 0), Vector(0, -1, 0), size[1], size[3])

            -- z
            mesh.QuadEasy(Vector(0, 0, i * size_subdivided[3] - offset[3]), Vector(0, 0, 1), size[2], size[1])
            mesh.QuadEasy(Vector(0, 0, i * size_subdivided[3] - offset[3]), Vector(0, 0, -1), size[2], size[1])
        end
	mesh.End()

    local obb = Vector(0.5, 0.5, 0.5) * size
    self:SetRenderBounds(-obb, obb)
end

function ENT:Initialize() 
    self:SetModel("models/props_junk/watermelon01.mdl")
    self:SetSolid(SOLID_VPHYSICS)
    self:SetMoveType(MOVETYPE_NONE)
    self:SetCollisionGroup(COLLISION_GROUP_WORLD)   -- no collide
    self:DrawShadow(false)
end

function ENT:SpawnFunction(ply, tr, class)
    local ent = ents.Create(class)
	ent:SetPos(tr.HitPos + tr.HitNormal * 10)
    ent:SetAngles(Angle())
	ent:Spawn()
    ent:Setsize_x(1000)
    ent:Setsize_y(1000)
    ent:Setsize_z(1000)
    ent:Setsubdivisions(100)
    ent:Setblur(8)
    ent:Setcloud_color(Vector(0.7, 0.7, 0.7))
    ent:Seteffect_ring(true)
    return ent
end

if SERVER then return end

local is_drawing = false
local sprite_material = Material("sprites/grip")
local volumetric_convar = CreateClientConVar("volumetrics_quality", "1", true, false, "1 = Low, 2 = Medium, 3 = High, 4 = Extreme", 1, 4)
local volumetric_rt
local additive_screenspace

local generate_volume_rt = function(_, _, new)
    local sanitized = math.Round(math.Clamp(tonumber(new), 1, 4))   -- can only be 1-4
    local multiplier = 1 / math.pow(2, 4 - sanitized)   -- quality: 1 = 1/8, 2 = 1/4, 3 = 1/2, 4 = 1/1
    volumetric_rt = GetRenderTargetEx("volumetric_cloud" .. sanitized, ScrW() * multiplier, ScrH() * multiplier, 0, 1, 2 + 4 + 8 + 256, 0, IMAGE_FORMAT_RGBA16161616F) 
    additive_screenspace = CreateMaterial("volumetric_additive" .. sanitized, "UnlitGeneric", {
        ["$additive"] = 1,
        ["$basetexture"] = volumetric_rt:GetName()
    })
end

cvars.AddChangeCallback("volumetrics_quality", generate_volume_rt)
generate_volume_rt(nil, nil, volumetric_convar:GetInt()) -- initialize

-- HACK HACK HACK! We need to write depth to the volume RT in order for it to render properly and not draw through walls
-- This is EXTREMELY expensive, as it requires rendering the scene 2 times!!
-- A solution would be allowing the ability to copy 1 rendertargets depth to another...
-- Related issue: https://github.com/Facepunch/garrysmod-requests/issues/2308
-- Exported for camera system usage
function VOLUMETRIC_DepthPass(view)
    is_drawing = true
    render.PushRenderTarget(volumetric_rt)
        render.RenderView(view or {drawviewmodel = false})
    render.PopRenderTarget()
    is_drawing = false
end

hook.Add("RenderScene", "volumetric_drawdepth", function()
    if #ents.FindByClass("volume_cloud") < 1 then return end
    VOLUMETRIC_DepthPass() 
end)

function ENT:GetRenderOrigin()
    -- Lock to the center of the current rendering view (Player or Camera)
    return EyePos() 
end

local mat_blurx	= Material( "pp/blurx" )
local mat_blury	= Material( "pp/blury" )
local blur = GetRenderTargetEx("volumetric_blur", ScrW() / 2, ScrH() / 2, 0, 1, 2 + 4 + 8 + 256, 0, IMAGE_FORMAT_RGBA16161616F) 

local function unfucked_BlurRenderTarget(rt, sizex, sizey, passes)
	mat_blurx:SetTexture("$basetexture", rt)
	mat_blury:SetTexture("$basetexture", blur)
	mat_blurx:SetFloat("$size", sizex)
	mat_blury:SetFloat("$size", sizey)

	for i=1, passes+1 do
		render.SetRenderTarget(blur)
		render.SetMaterial(mat_blurx)
		render.DrawScreenQuad()

		render.SetRenderTarget(rt)
		render.SetMaterial(mat_blury)
		render.DrawScreenQuad()
	end
end

function ENT:Draw(flags)
    if is_drawing then return end     -- don't render, expensive for no reason
    if halo.RenderedEntity() == self then return end 

    self:SetRenderMode(RENDERMODE_TRANSALPHA)   -- force transparent
    self:RemoveAllDecals() 

    local prev = render.GetRenderTarget()
    render.SetRenderTarget(volumetric_rt)    -- volume RT is 1/64th resolution which drastically speeds up drawing compute
        render.Clear(0, 0, 0, 0)
        self:DrawModel()    -- calls GetRenderMesh
        local blur = self:Getblur()
        if blur > 0 then
            unfucked_BlurRenderTarget(volumetric_rt, self:Getblur(), self:Getblur(), 1)
        end
    render.SetRenderTarget(prev)

    -- add volumetric data back to screen
    render.SetMaterial(additive_screenspace)
    render.DrawScreenQuad()
    --render.DrawTextureToScreenRect(volumetric_rt, 0, 0, ScrW() / 4, ScrH() / 4)

    -- Excess effects (effects ring + bounding box)
    -- Only draws if physgun or toolgun is being held
    if !self:Geteffect_ring() then return end

    local lp = LocalPlayer()
    if !IsValid(lp) then return end

    local weapon = lp:GetActiveWeapon()
    if !IsValid(weapon) then return end

    local class = weapon:GetClass()
    if class != "weapon_physgun" and class != "gmod_tool" and class != "weapon_physcannon" then return end

    render.SetMaterial(sprite_material)
    render.DrawSprite(self:GetPos(), 15, 15)

    local mins, maxs = self:GetRenderBounds()
    render.DrawWireframeBox(self:GetPos(), self:GetAngles(), mins, maxs, color_white, true)
end

local black = GetRenderTarget("volumetric_envmap", 1, 1)
local default_material = CreateMaterial("volumetric_default", "VertexLitGeneric", {
    ["$additive"] = 1,
    ["$envmap"] = black:GetName(),
    ["$translucent"] = 1,
    ["$color2"] = "[0.1 0.1 0.1]",
    ["$nocull"] = 1,
})

function ENT:GetRenderMesh() 
    if self:Getenvironment_fog() then 
        default_material:SetUndefined("$envmap")
    else
        default_material:SetTexture("$envmap", black:GetName())
    end
    return {Mesh = self.RENDER_MESH, Material = default_material}
end