require("niknaks")

local shaderName = "SSR"

local r_ssr						= CreateClientConVar( "r_ssr", "0", true, false, "Screen Space Reflections.", 0, 1 )
local r_ssr_stencil				= CreateClientConVar( "r_ssr_stencil", "1", true, false, "Screen Space Reflections by Stencil.", 0, 1 )
local r_ssr_intensity			= CreateClientConVar( "r_ssr_intensity", "4", true, false, "SSR Intensity.", 0.25, 20 )
local r_ssr_stencil_intensity	= CreateClientConVar( "r_ssr_stencil_intensity", "4", true, false, "SSR Intensity.", 0.25, 20 )
local r_ssr_luma				= CreateClientConVar( "r_ssr_luma", "1", true, false, "SSR Luma power.", 0, 20 )
local r_ssr_distance			= CreateClientConVar( "r_ssr_distance", "5000", true, false, "SSR Luma power.", 192, 20000 )
local r_ssr_length 				= CreateClientConVar( "r_ssr_length", "14", true, false, "SSR Ray start length.", 1, 46 )
local r_ssr_quality				= CreateClientConVar( "r_ssr_quality", "2", true, false, "SSR quality.", 1, 3 )
local r_ssr_debug				= CreateClientConVar( "r_ssr_debug", "0", false, false, "SSR debug mode.", 0, 1 )
local r_ssr_nomaks				= CreateClientConVar( "r_ssr_nomaks", "0", true, false, "Screen Space Reflections disabled mask.", 0, 1 )

local r_ssr_contrast 		= CreateClientConVar( "r_ssr_contrast", "0", true, false, "Screen Space Reflections contrast.", 0, 1 )
local r_ssr_saturation_r 	= CreateClientConVar( "r_ssr_saturation_r", "255", true, false, "Screen Space Reflections saturation r.", 0, 255 )
local r_ssr_saturation_g 	= CreateClientConVar( "r_ssr_saturation_g", "255", true, false, "Screen Space Reflections saturation g.", 0, 255 )
local r_ssr_saturation_b 	= CreateClientConVar( "r_ssr_saturation_b", "255", true, false, "Screen Space Reflections saturation b.", 0, 255 )
local r_ssr_tint_r 			= CreateClientConVar( "r_ssr_tint_r", "128", true, false, "Screen Space Reflections tint r.", 0, 255 )
local r_ssr_tint_g 			= CreateClientConVar( "r_ssr_tint_g", "128", true, false, "Screen Space Reflections tint g.", 0, 255 )
local r_ssr_tint_b 			= CreateClientConVar( "r_ssr_tint_b", "128", true, false, "Screen Space Reflections tint b.", 0, 255 )

list.Set( "PostProcess", "#r_ssr.name", {
	["icon"] = "gui/postprocess/ssr.jpg",
	["convar"] = r_ssr:GetName(),
	["category"] = "#shaders_pp",
	["cpanel"] = function( panel )

		panel:Help( "#r_ssr.desc" )

		panel:AddControl( "ComboBox", {
			["MenuButton"] = 1,
			["Folder"] = shaderName,
			["Options"] = {
				[ "#preset.default" ] = {
					[ r_ssr:GetName() ] = r_ssr:GetDefault(),
					[ r_ssr_intensity:GetName() ] = r_ssr_intensity:GetDefault(),
					[ r_ssr_stencil_intensity:GetName() ] = r_ssr_stencil_intensity:GetDefault(),
					[ r_ssr_luma:GetName() ] = r_ssr_luma:GetDefault(),
					[ r_ssr_debug:GetName() ] = r_ssr_debug:GetDefault(),
					[ r_ssr_quality:GetName() ] = r_ssr_quality:GetDefault(),
					[ r_ssr_distance:GetName() ] = r_ssr_distance:GetDefault(),
					[ r_ssr_length:GetName() ] = r_ssr_length:GetDefault(),
					[ r_ssr_contrast:GetName() ] = r_ssr_contrast:GetDefault(),
					[ r_ssr_saturation_r:GetName() ] = r_ssr_saturation_r:GetDefault(),
					[ r_ssr_saturation_g:GetName() ] = r_ssr_saturation_g:GetDefault(),
					[ r_ssr_saturation_b:GetName() ] = r_ssr_saturation_b:GetDefault(),
					[ r_ssr_tint_r:GetName() ] = r_ssr_tint_r:GetDefault(),
					[ r_ssr_tint_g:GetName() ] = r_ssr_tint_g:GetDefault(),
					[ r_ssr_tint_b:GetName() ] = r_ssr_tint_b:GetDefault(),
					[ r_ssr_nomaks:GetName() ] = r_ssr_nomaks:GetDefault(),
				},
			},
			["CVars"] = {
				r_ssr:GetName(),
				r_ssr_intensity:GetName(),
				r_ssr_stencil_intensity:GetName(),
				r_ssr_luma:GetName(),
				r_ssr_debug:GetName(),
				r_ssr_quality:GetName(),
				r_ssr_distance:GetName(),
				r_ssr_length:GetName(),
				r_ssr_nomaks:GetName(),
				r_ssr_contrast:GetName(),
				r_ssr_saturation_r:GetName(),
				r_ssr_saturation_g:GetName(),
				r_ssr_saturation_b:GetName(),
				r_ssr_tint_r:GetName(),
				r_ssr_tint_g:GetName(),
				r_ssr_tint_b:GetName(),
			}
		} )	

		panel:AddControl( "CheckBox", {
			["Label"] = "#r_ssr.enable",
			["Command"] = r_ssr:GetName()
		} )

		local pnl = panel:AddControl( "combobox", {
			["Label"] = "#r_ssr.quality",
			["Command"] = r_ssr_quality:GetName(),
			["Options"] = {},
			["CVars"] = {
				r_ssr_quality:GetName(),
			},
			["Help"] = false,
		} )

		pnl:AddChoice( "#r_ssr.low", 	{[ r_ssr_quality:GetName() ] = "1"}, false, nil )
		pnl:AddChoice( "#r_ssr.medium", {[ r_ssr_quality:GetName() ] = "2"}, false, nil )
		pnl:AddChoice( "#r_ssr.hight", 	{[ r_ssr_quality:GetName() ] = "3"}, false, nil )
		pnl:SetSortItems( false )
		pnl:ChooseOptionID( math.Clamp(0, r_ssr_quality:GetInt(), #pnl.Choices) )

		panel:AddControl( "Slider", {
			["Label"] = "#r_ssr.intensity",
			["Command"] = r_ssr_intensity:GetName(),
			["Min"] = tostring( r_ssr_intensity:GetMin() ),
			["Max"] = tostring( r_ssr_intensity:GetMax() ),
			["Type"] = "Float",
			["Help"] = false,
		} )

		panel:AddControl( "CheckBox", {
			["Label"] = "#r_ssr.stencil_enable",
			["Command"] = r_ssr_stencil:GetName()
		} )

		panel:AddControl( "Slider", {
			["Label"] = "#r_ssr.stencil_intensity",
			["Command"] = r_ssr_stencil_intensity:GetName(),
			["Min"] = tostring( r_ssr_stencil_intensity:GetMin() ),
			["Max"] = tostring( r_ssr_stencil_intensity:GetMax() ),
			["Type"] = "Float",
			["Help"] = false,
		} )

		panel:AddControl( "Slider", {
			["Label"] = "#r_ssr.luma",
			["Command"] = r_ssr_luma:GetName(),
			["Min"] = tostring( r_ssr_luma:GetMin() ),
			["Max"] = tostring( r_ssr_luma:GetMax() ),
			["Type"] = "Float",
			["Help"] = false,
		} )

		panel:AddControl( "Slider", {
			["Label"] = "#r_ssr.distance",
			["Command"] = r_ssr_distance:GetName(),
			["Min"] = tostring( r_ssr_distance:GetMin() ),
			["Max"] = tostring( r_ssr_distance:GetMax() ),
			["Type"] = "Float",
			["Help"] = false,
		} )

		panel:AddControl( "Slider", {
			["Label"] = "#r_ssr.length",
			["Command"] = r_ssr_length:GetName(),
			["Min"] = tostring( r_ssr_length:GetMin() ),
			["Max"] = tostring( r_ssr_length:GetMax() ),
			["Type"] = "Float",
			["Help"] = false,
		} )

		panel:AddControl( "Slider", {
			["Label"] = "#r_ssr.contrast",
			["Command"] = r_ssr_contrast:GetName(),
			["Min"] = tostring( r_ssr_contrast:GetMin() ),
			["Max"] = tostring( r_ssr_contrast:GetMax() ),
			["Type"] = "Float",
			["Help"] = false,
		} )

		panel:AddControl( "Color", {
			["Label"] 	= "#r_ssr.saturation",
			["Red"] 	= r_ssr_saturation_r:GetName(),
			["Green"]	= r_ssr_saturation_g:GetName(),
			["Blue"] 	= r_ssr_saturation_b:GetName(),
		} )
	
		panel:AddControl( "Color", {
			["Label"] 	= "#r_ssr.tint",
			["Red"] 	= r_ssr_tint_r:GetName(),
			["Green"]	= r_ssr_tint_g:GetName(),
			["Blue"] 	= r_ssr_tint_b:GetName(),
		} )

		panel:AddControl( "CheckBox", {
			["Label"] = "#r_ssr.debug",
			["Command"] = r_ssr_debug:GetName()
		} )

		panel:AddControl( "CheckBox", {
			["Label"] = "#r_ssr.nomaks",
			["Command"] = r_ssr_nomaks:GetName()
		} )

	end
} )

local screentexture = render.GetScreenEffectTexture()
local mat_ssr = Material("pp/pp_ssr_low")
local mat_ssr_stencil = Material("pp/pp_ssr_stencil_low")
local debug_mode = false

local function ssr_setfloat(str, value)
	mat_ssr:SetFloat(str, value)
	mat_ssr_stencil:SetFloat(str, value)
end

local function ssr_setmatrix(str, matrix)
	mat_ssr:SetMatrix(str, matrix)
	mat_ssr_stencil:SetMatrix(str, matrix)
end

local function InitSSR()
	local rt_specular_bump = GetRenderTargetEx("_rt_SSR_bumps", ScrW(), ScrH(),
		RT_SIZE_FULL_FRAME_BUFFER,
		MATERIAL_RT_DEPTH_ONLY,
		bit.bor(4, 8, 16, 256, 512, 65536, 8388608),
		0,
		IMAGE_FORMAT_RGBA8888
	)

	local ssr_bump_ref = Material("pp/ssr_bump")

	local shader_mat = ssr_bump_ref:GetShader()
	local shader_keyvalues = ssr_bump_ref:GetKeyValues()
	shader_keyvalues["$flags_defined"] = nil
	shader_keyvalues["$flags_defined2"] = nil
	shader_keyvalues["$flags"] = nil
	shader_keyvalues["$flags2"] = nil

	local ssr_bump_ref_alphatest = Material("pp/ssr_bump_alphatest")
	local shader_alphatest_keyvalues = ssr_bump_ref:GetKeyValues()
	shader_alphatest_keyvalues["$flags_defined"] = nil
	shader_alphatest_keyvalues["$flags_defined2"] = nil
	shader_alphatest_keyvalues["$flags"] = nil
	shader_alphatest_keyvalues["$flags2"] = nil


	local cachedMaterials = {}

	local function getMaterial(name)
		cachedMaterials[name] = cachedMaterials[name] or Material(name)
		return cachedMaterials[name]
	end

	local function createMaterial(materialPath,shader,keyvalues)
		cachedMaterials[materialPath] = cachedMaterials[materialPath] or CreateMaterial(materialPath,shader,keyvalues)
		return cachedMaterials[materialPath]
	end

	local function getenvmaptint(mat)
		local envmaptint = mat:GetVector("$envmaptint") or vector_origin
		envmaptint = (envmaptint.x+envmaptint.y+envmaptint.z)/3
		return envmaptint
	end

	local function CheckPhong(tex)
		local patch = "materials/"..tex..".vmt"
		local mat_file = file.Read( patch, "GAME" )

		local phong = false

		local orig_mat = getMaterial( tex )

		if mat_file then
			local key_values = util.KeyValuesToTable( mat_file )
			phong = (key_values["$phong"] or 0) >= 1 or getenvmaptint(orig_mat) > 0
		end

		if phong then
			local bump = orig_mat:GetTexture("$bumpmap")
			if !bump or bump:IsError() then
				phong = false
			end
		end

		return phong, orig_mat
	end

	local vertex_limit = math.floor(65535/3)

	local function getSum(mat)
		local summ = 0

		local bump = mat:GetTexture("$bumpmap")
		if !bump or bump:IsError() then
			return summ
		end

		local envmaptint = getenvmaptint(mat)
		summ = (envmaptint ^ 2.2) * (mat:GetFloat("$phongboost") or 1)
		summ = math.Clamp(summ, 0, 1)

		return summ
	end

	local phys_rougness_values = {
		-- special
		["default"] = 0.85,
		["default_silent"] = 0.85,
		["floatingstandable"] = 0.3,
		["item"] = 0.4,
		["ladder"] = 0.6,
		["woodladder"] = 0.7,
		["no_decal"] = 0.5,
		["player"] = 0.3,
		["player_control_clip"] = 0.3,
		
		-- concrete/rock
		["boulder"] = 0.9,
		["brick"] = 0.8,
		["concrete"] = 0.9,
		["concrete_block"] = 0.9,
		["gravel"] = 0.95,
		["rock"] = 0.85,
		
		-- metal
		["canister"] = 0.4,
		["chain"] = 0.5,
		["chainlink"] = 0.4,
		["grenade"] = 0.3,
		["metal"] = 0.2,
		["metal_barrel"] = 0.3,
		["floating_metal_barrel"] = 0.3,
		["metal_bouncy"] = 0.2,
		["metal_box"] = 0.25,
		["metalgrate"] = 0.4,
		["metalpanel"] = 0.3,
		["metalvent"] = 0.35,
		["paintcan"] = 0.3,
		["popcan"] = 0.25,
		["roller"] = 0.4,
		["slipperymetal"] = 0.1,
		["solidmetal"] = 0.2,
		["weapon"] = 0.25,
		
		-- wood
		["wood"] = 0.6,
		["wood_box"] = 0.65,
		["wood_crate"] = 0.7,
		["wood_furniture"] = 0.5,
		["wood_lowdensity"] = 0.6,
		["wood_plank"] = 0.55,
		["wood_panel"] = 0.5,
		["wood_solid"] = 0.7,
		
		-- terrain
		["dirt"] = 0.9,
		["grass"] = 0.95,
		["mud"] = 0.98,
		["quicksand"] = 1.0,
		["sand"] = 0.85,
		["slipperyslime"] = 0.1,
		
		-- liquid
		["slime"] = 0.05,
		["water"] = 0.0,
		["wade"] = 0.0,
		
		-- frozen
		["ice"] = 0.05,
		["snow"] = 0.8,
		
		-- organic
		["alienflesh"] = 0.7,
		["armorflesh"] = 0.4,
		["bloodyflesh"] = 0.8,
		["flesh"] = 0.6,
		["foliage"] = 0.9,
		["watermelon"] = 0.7,
		
		-- manufactured
		["glass"] = 0.02,
		["glassbottle"] = 0.03,
		["tile"] = 0.1,
		["paper"] = 0.8,
		["papercup"] = 0.7,
		["cardboard"] = 0.75,
		["plaster"] = 0.6,
		["plastic_barrel"] = 0.3,
		["plastic_barrel_buoyant"] = 0.3,
		["plastic_box"] = 0.25,
		["plastic"] = 0.2,
		["rubber"] = 0.6,
		["rubbertire"] = 0.7,
		["slidingrubbertire"] = 0.65,
		["slidingrubbertire_front"] = 0.65,
		["slidingrubbertire_rear"] = 0.65,
		["jeeptire"] = 0.7,
		["brakingrubbertire"] = 0.7,
		["porcelain"] = 0.1,
		
		-- miscellaneous
		["carpet"] = 0.9,
		["ceiling_tile"] = 0.2,
		["computer"] = 0.3,
		["pottery"] = 0.4
	}

	local function createSpecMat(tex, depthwrite_shader)
		local orig_mat = getMaterial( tex )
		local bump = orig_mat:GetTexture("$bumpmap")

		local envmapmask = orig_mat:GetTexture("$envmapmask")
		local basecolor = orig_mat:GetTexture("$basecolor")

		local basealphaenvmapmask = (orig_mat:GetInt("$basealphaenvmapmask")) or 0 > 1
		local ssrtint = getSum(orig_mat)

		local patch = "materials/"..tex..".vmt"
		local mat_file = file.Read( patch, "GAME" )
		local key_values = util.KeyValuesToTable( mat_file )

		local surfaceprop = key_values["$surfaceprop"] or "default"
		surfaceprop = string.lower(surfaceprop)

		if ssrtint == 1 then -- default
			ssrtint = 1 - (phys_rougness_values[surfaceprop] or phys_rougness_values["default"])
		end

		local alphatest = (key_values["$alphatest"] or 0) >= 1
		
		local mat = createMaterial(orig_mat:GetName().."_ssr", shader_mat, alphatest and shader_alphatest_keyvalues or shader_keyvalues )

		if envmapmask and !envmapmask:IsError() then
			mat:SetTexture("$texture3", envmapmask)
			mat:SetFloat("$c1_z", 2 )
		elseif basealphaenvmapmask and basecolor and !basecolor:IsError() then
			mat:SetTexture("$basetexture", basecolor)
			mat:SetFloat("$c1_z", 1 )
		end

		mat:SetTexture("$texture1", bump)
		mat:SetTexture("$texture2", shaderlib.rt_WPDepth)
		mat:SetFloat("$flags2", 130)
		mat:SetFloat("$c1_x", ssrtint)

		mat:SetFloat("$c0_z", key_values["$alphatestreference"] or 0.5)

		return mat
	end

	local function tableAdd(dest, source)
		for i = 1, #source do
			dest[#dest + 1] = source[i]
		end
		return dest
	end

	SSR_MESHES = SSR_MESHES or {}
	SSR_MATS = SSR_MATS or {}

	local blacklist_mat = {
		["tools/toolsskybox"] = true,
	}

	local function BuildMeshes(includeDisplacment)
		if SSR_MESHES and !table.IsEmpty(SSR_MESHES) then
			for i = 1,#SSR_MESHES do
				local _mesh = SSR_MESHES[i]
				if IsValid(_mesh) then
					_mesh:Destroy()
				end
			end
		end

		local faces = NikNaks.CurrentMap:GetFaces(includeDisplacment)
		local mats_vertexes = {}

		for i = 1, #faces do
			local face = faces[i]

			if face:HasTexInfoFlag(0x08) then continue end
			if face:GetEntity().classname != "worldspawn" then continue end
			if face:IsSkyBox() then continue end
			if face:IsSkyBox3D() then continue end

			local tex = string.lower( face:GetTexData().nameStringTableID )
			if blacklist_mat[tex] then continue end

			local phong, orig_mat = CheckPhong(tex)
			local ssrtint = getSum(orig_mat)

			if phong or ssrtint > 0 then
				local triangles = face:GenerateVertexTriangleData()

				if !mats_vertexes[tex] then mats_vertexes[tex] = {} end

				local index = #mats_vertexes[tex]

				if !mats_vertexes[tex][index] then mats_vertexes[tex][index] = {} end

				if #triangles + #mats_vertexes[tex][index] > vertex_limit then
					index = index + 1
				end

				if !mats_vertexes[tex][index] then mats_vertexes[tex][index] = {} end

				tableAdd(mats_vertexes[tex][index], triangles)
			end
		end

		local meshes = {}
		local mats = {}

		for tex,v in pairs(mats_vertexes) do
			for index, vertexes in pairs(v) do
				local _mesh = Mesh()
				_mesh:BuildFromTriangles(vertexes)
				local i = #meshes + 1
				mats[i] = createSpecMat(tex)
				meshes[i] = _mesh
			end
		end

		BUILDED_SSR_MESHES = true

		return meshes, mats
	end

	local includeDisplacment = true

	if !BUILDED_SSR_MESHES then
		SSR_MESHES, SSR_MATS = BuildMeshes(includeDisplacment)
	end

	local ssr_mats = {
		Material("pp/pp_ssr_low");
		Material("pp/pp_ssr_medium");
		Material("pp/pp_ssr_hight");
	}

	local ssr_stencil_mats = {
		Material("pp/pp_ssr_stencil_low");
		Material("pp/pp_ssr_stencil_medium");
		Material("pp/pp_ssr_stencil_hight");
	}

	local hook_name = "PostDrawReconstructionEffects"

	STENCIL_SSR = 0x30

	local white_classes = {}
	for name_hook, func in pairs(hook.GetTable()["ConfigClassesSSR"] or {}) do
		table.Merge(white_classes, func())
	end

	/*
	local white_models = {}
	for name_hook, func in pairs(hook.GetTable()["ConfigModelsSSR"] or {}) do
		local result = func()
		for k,v in pairs(result) do
			result[string.lower(k)] = v
		end
		table.Merge(white_models, result)
	end
	*/

	SSR_ENT_NUM = SSR_ENT_NUM or 0
	SSR_ENTS_INDEX = SSR_ENTS_INDEX or {}

	hook.Add("PostCleanupMap", shaderName, function()
		SSR_ENT_NUM = 0
		SSR_ENTS_INDEX = {}
	end)

	hook.Add( "OnEntityCreated", shaderName, function( ent )
		local ply = LocalPlayer()
		if !IsValid(ply) then return end
		local class = ent:GetClass()
		if class == "gmod_hands" then return end
		if ent:IsPlayer() then return end
		local model = ent:GetModel()

		if !white_classes[class] then return end --  and !white_models[model]
		
		SSR_ENT_NUM = SSR_ENT_NUM + 1
		SSR_ENTS_INDEX[ent:EntIndex()] = true

		timer.Simple(0, function()

			ent.RenderOverride = function(self, flags)
				if halo.RenderedEntity() == self then self:DrawModel(flags) return end -- Rubat's fix

				local rt = render.GetRenderTarget()
				if rt and rt:GetName() == "_rt_waterreflection" then self:DrawModel(flags) return end

				render.SetStencilEnable( true )

			    render.SetStencilWriteMask(0xFF)
			    render.SetStencilTestMask(0xFF)
			    render.SetStencilReferenceValue(STENCIL_SSR)

			    render.SetStencilCompareFunction(STENCIL_ALWAYS)
			    render.SetStencilPassOperation(STENCIL_REPLACE)
			    render.SetStencilFailOperation(STENCIL_KEEP)
			    render.SetStencilZFailOperation(STENCIL_KEEP)

				self:DrawModel(flags)

				render.SetStencilEnable( false )
			end
		end)
	end )

	hook.Add("EntityRemoved", shaderName, function(ent)
		if !ent:IsValid() then return end

		local index = ent:EntIndex()

		if SSR_ENTS_INDEX[index] then
			SSR_ENT_NUM = math.max(0, SSR_ENT_NUM - 1)
		end
	end)	

	hook.Add("ShutDown", shaderName, function()
		hook.Remove("EntityRemoved", shaderName) -- фикс скриптовой ошибки рендера игрока при выходе с сервера
	end)

	local function EnableStencilSSR()
		hook.Add("DrawStencilSSR", shaderName, function()
			render.SetStencilEnable(true)

			render.SetStencilPassOperation(STENCIL_KEEP)
			render.SetStencilFailOperation(STENCIL_KEEP)
			render.SetStencilZFailOperation(STENCIL_KEEP)
			render.SetStencilCompareFunction(STENCIL_EQUAL)

			render.SetStencilReferenceValue(STENCIL_SSR)

			render.SetMaterial(mat_ssr_stencil)
			render.DrawScreenQuad()

			render.SetStencilEnable(false)
		end)
	end

	local function EnableDebugMode()
		hook.Add("HUDPaint", shaderName, function()
			render.DrawTextureToScreenRect(rt_specular_bump, 0, 0, ScrW(), ScrH())
		end)
	end

	local function EnableSSR()
		if !GSHADER then
			LocalPlayer():ChatPrint( "(Missing addon GShader library) Please install GShader library to correctly work of ssr https://steamcommunity.com/sharedfiles/filedetails/?id=3542644649." )
			return
		end

		if GetConVar("mat_aaquality"):GetInt() > 0 then
			LocalPlayer():ChatPrint( "CAUTION! MSAA NOT SUPPORT DEFERRED RENDER. Use SMAA or FXAA addon!" )
		end

		if !GetConVar("r_shaderlib"):GetBool() then  RunConsoleCommand("r_shaderlib", "1") end
		if !GetConVar("r_shaderlib_depthbuffer"):GetBool() then  RunConsoleCommand("r_shaderlib_depthbuffer", "1") end

		hook.Add("PreDrawSSR", shaderName, function()
			cam.Start3D()
			render.PushRenderTarget(rt_specular_bump)
				render.Clear(0,0,0,0)
				render.ClearDepth()
				render.OverrideDepthEnable(true,true)

				for i = 1, #SSR_MESHES do
					render.SetMaterial(SSR_MATS[i])

					local _mesh = SSR_MESHES[i]
					if IsValid(_mesh) then
						_mesh:Draw()
					end
				end

				render.OverrideDepthEnable(false,false)
			render.PopRenderTarget()
			cam.End3D()
		end)

		if r_ssr_stencil:GetBool() then EnableStencilSSR() end
		if r_ssr_debug:GetBool() then EnableDebugMode() end

		hook.Add(hook_name, shaderName, function(viewSetup, ViewProj, ViewProjTr)
			hook.Run("PreDrawSSR")
			viewSetup = viewSetup or render.GetViewSetup()
			local pos = viewSetup.origin

			ViewProj = ViewProj or shaderlib.GetViewProjMatrix(viewSetup)
			ssr_setmatrix("$viewprojmat", ViewProj)

			ssr_setfloat("$c0_x", pos.x)
			ssr_setfloat("$c0_y", pos.y)
			ssr_setfloat("$c0_z", pos.z)

			render.UpdateScreenEffectTexture()
			render.CopyRenderTargetToTexture(screentexture)
			
			if !debug_mode then
				render.OverrideBlend(true, BLEND_ONE, BLEND_ONE, BLENDFUNC_ADD)
			end

			local nomask = r_ssr_nomaks:GetBool()
			render.SetMaterial(nomask and mat_ssr_stencil or mat_ssr)
			render.DrawScreenQuad()
			
			if SSR_ENT_NUM > 0 and !nomask then
				hook.Run("DrawStencilSSR")
			end
	
			render.OverrideBlend(false)
		end)
	end

	cvars.AddChangeCallback( r_ssr:GetName(), function( convar_name, _, identifier )
		local enabled = identifier == "1"

		if enabled then
			EnableSSR()
		else
			hook.Remove("RenderScreenspaceEffects", shaderName)
			hook.Remove("PostDrawReconstructionEffects", shaderName)
			hook.Remove("HUDPaint", shaderName)
			hook.Remove("PreDrawSSR", shaderName)
			hook.Remove("DrawStencilSSR", shaderName)
		end
	end, shaderName )

	cvars.AddChangeCallback( r_ssr_stencil:GetName(), function( convar_name, _, identifier )
		local enabled = identifier == "1"

		if enabled then
			EnableStencilSSR()
		else
			hook.Remove("DrawStencilSSR", shaderName)
		end
	end, shaderName )
	
	cvars.AddChangeCallback( r_ssr_debug:GetName(), function( convar_name, _, identifier )
		local enabled = identifier == "1"
		debug_mode = enabled

		if enabled then
			EnableDebugMode()
		else
			hook.Remove("HUDPaint", shaderName)
		end
	end, shaderName )

	cvars.AddChangeCallback( r_ssr_intensity:GetName(), function( convar_name, _, identifier )
		mat_ssr:SetFloat("$c1_y", identifier)
	end, shaderName )

	cvars.AddChangeCallback( r_ssr_stencil_intensity:GetName(), function( convar_name, _, identifier )
		mat_ssr_stencil:SetFloat("$c1_y", identifier)
	end, shaderName )

	cvars.AddChangeCallback( r_ssr_luma:GetName(), function( convar_name, _, identifier )
		ssr_setfloat("$c1_z", identifier)
	end, shaderName )

	cvars.AddChangeCallback( r_ssr_contrast:GetName(), function( convar_name, _, identifier )
		ssr_setfloat("$c3_w", identifier)
	end, shaderName )

	cvars.AddChangeCallback( r_ssr_tint_r:GetName(), function( convar_name, _, identifier )
		ssr_setfloat("$c3_x", tonumber(identifier)/255 )
	end, shaderName )

	cvars.AddChangeCallback( r_ssr_tint_g:GetName(), function( convar_name, _, identifier )
		ssr_setfloat("$c3_y", tonumber(identifier)/255)
	end, shaderName )

	cvars.AddChangeCallback( r_ssr_tint_b:GetName(), function( convar_name, _, identifier )
		ssr_setfloat("$c3_z", tonumber(identifier)/255)
	end, shaderName )

	local mData = Matrix()

	cvars.AddChangeCallback( r_ssr_saturation_r:GetName(), function( convar_name, _, identifier )
		mData:SetField(1, 1, tonumber(identifier)/255)
		ssr_setmatrix("$INVVIEWPROJMAT", mData)
	end, shaderName )

	cvars.AddChangeCallback( r_ssr_saturation_g:GetName(), function( convar_name, _, identifier )
		mData:SetField(2, 1, tonumber(identifier)/255)
		ssr_setmatrix("$INVVIEWPROJMAT", mData)
	end, shaderName )

	cvars.AddChangeCallback( r_ssr_saturation_b:GetName(), function( convar_name, _, identifier )
		mData:SetField(3, 1, tonumber(identifier)/255)
		ssr_setmatrix("$INVVIEWPROJMAT", mData)
	end, shaderName )

	cvars.AddChangeCallback( r_ssr_distance:GetName(), function( convar_name, _, identifier )
		local dist = tonumber( identifier )
		ssr_setfloat("$c2_z", dist)
		ssr_setfloat("$c2_w", dist*1.2)
	end, shaderName )

	cvars.AddChangeCallback( r_ssr_length:GetName(), function( convar_name, _, identifier )
		ssr_setfloat("$c2_x", identifier)
	end, shaderName )

	local function InitParams()
		mat_ssr:SetFloat("$c1_y", r_ssr_intensity:GetFloat())
		mat_ssr_stencil:SetFloat("$c1_y", r_ssr_stencil_intensity:GetFloat())

		ssr_setfloat("$c1_z", r_ssr_luma:GetFloat())
		local dist = r_ssr_distance:GetFloat()
		ssr_setfloat("$c2_z", dist)
		ssr_setfloat("$c2_w", dist*1.2)
		ssr_setfloat("$c2_x", r_ssr_length:GetFloat())
		ssr_setfloat("$c3_w", r_ssr_contrast:GetFloat())
		ssr_setfloat("$c3_x", r_ssr_tint_r:GetFloat()/255)
		ssr_setfloat("$c3_y", r_ssr_tint_g:GetFloat()/255)
		ssr_setfloat("$c3_z", r_ssr_tint_b:GetFloat()/255)

		mData:SetField(1, 1, r_ssr_saturation_r:GetFloat()/255)
		mData:SetField(2, 1, r_ssr_saturation_g:GetFloat()/255)
		mData:SetField(3, 1, r_ssr_saturation_b:GetFloat()/255)
		ssr_setmatrix("$INVVIEWPROJMAT", mData)
	end

	cvars.AddChangeCallback( r_ssr_quality:GetName(), function( convar_name, _, identifier )
		local i = tonumber(identifier)

		mat_ssr = ssr_mats[ i ]
		mat_ssr_stencil = ssr_stencil_mats[ i ]

		InitParams()
	end, shaderName )

	timer.Simple(0, function()
		local i = math.Clamp( math.floor( r_ssr_quality:GetInt() ), 1, #ssr_mats )
		mat_ssr = ssr_mats[ i ] or ssr_mats[ 1 ]
		mat_ssr_stencil = ssr_stencil_mats[ i ] or ssr_stencil_mats[ 1 ]
		if r_ssr:GetBool() then EnableSSR()  end
		InitParams()
	end)

	SSR_INITED = true
end

if SSR_INITED then
	InitSSR()
end

hook.Add("PostCEFCodecFixStatus", shaderName, function()
	timer.Simple(0, function()
		InitSSR()
	end)
end)

