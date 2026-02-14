
// LVutner&Akabenko

local shaderName = "SSAOPlus"

local pp_ssao 						= CreateClientConVar( "pp_ssao_plus", "0", true, false, "Enable/Disable screen space ambient occlusion.", 0, 1 )
local pp_ssao_plus_size				= CreateClientConVar( "pp_ssao_plus_size", "1", true, false, "SSAO rt size mul.", 0.5, 1 )
local pp_ssao_plus_contrast 		= CreateClientConVar( "pp_ssao_plus_contrast", "2", true, false, "SSAO contrast.", 1, 10 )
local pp_ssao_plus_radius 			= CreateClientConVar( "pp_ssao_plus_radius", "16", true, false, "SSAO radius.", 8, 64 )	
local pp_ssao_plus_bias 			= CreateClientConVar( "pp_ssao_plus_bias", "0.2", true, false, "SSAO bias.", 0.15, 0.5 )
local pp_ssao_plus_bias_offset		= CreateClientConVar( "pp_ssao_plus_bias_offset", "130", true, false, "SSAO offset.", 1, 200 )
local pp_ssao_plus_translucent 		= CreateClientConVar( "pp_ssao_plus_translucent", "0", true, false, "Translucent fix.", 0, 1 )
local pp_ssao_plus_weapon 			= CreateClientConVar( "pp_ssao_plus_weapon", "0", true, false, "Weapon Translucent fix.", 0, 1 )
local pp_ssao_plus_quality 			= CreateClientConVar( "pp_ssao_plus_quality", "2", true, false, "SSAO quality.", 1, 4 )
local pp_ssao_plus_debug 			= CreateClientConVar( "pp_ssao_plus_debug", "0", false, false, "SSAO quality.", 0, 1 )
local pp_ssao_plus_scale 			= CreateClientConVar( "pp_ssao_plus_scale", "1", true, false, "SSAO rt scale.", 0.25, 1 )

list.Set( "PostProcess", "#pp_ssao.name", {
	["icon"] = "gui/postprocess/ssao.jpg",
	["convar"] = pp_ssao:GetName(),
	["category"] = "#shaders_pp",
	["cpanel"] = function( panel )
		panel:AddControl( "ComboBox", {
			["MenuButton"] = 1,
			["Folder"] = "ssao",
			["Options"] = {
				[ "#preset.default" ] = {
					[ pp_ssao:GetName() ] = pp_ssao:GetDefault(),
					[ pp_ssao_plus_contrast:GetName() ] = pp_ssao_plus_contrast:GetDefault(),
					[ pp_ssao_plus_radius:GetName() ] = pp_ssao_plus_radius:GetDefault(),
					--[ pp_ssao_plus_quality:GetName() ] = pp_ssao_plus_quality:GetDefault(),
					[ pp_ssao_plus_bias:GetName() ] = pp_ssao_plus_bias:GetDefault(),
					[ pp_ssao_plus_bias_offset:GetName() ] = pp_ssao_plus_bias_offset:GetDefault(),
					[ pp_ssao_plus_size:GetName() ] = pp_ssao_plus_size:GetDefault(),
					[ pp_ssao_plus_weapon:GetName() ] = pp_ssao_plus_weapon:GetDefault(),
					[ pp_ssao_plus_translucent:GetName() ] = pp_ssao_plus_translucent:GetDefault(),
					[ pp_ssao_plus_debug:GetName() ] = pp_ssao_plus_debug:GetDefault(),
					[ pp_ssao_plus_scale:GetName() ] = pp_ssao_plus_scale:GetDefault(),
				},
			},
			["CVars"] = {
				pp_ssao:GetName(),
				pp_ssao_plus_contrast:GetName(),
				pp_ssao_plus_bias:GetName(),
				pp_ssao_plus_radius:GetName(),
				pp_ssao_plus_weapon:GetName(),
				pp_ssao_plus_bias_offset:GetName(),
				pp_ssao_plus_size:GetName(),
				pp_ssao_plus_debug:GetName(),
				pp_ssao_plus_scale:GetName(),
				--pp_ssao_plus_quality:GetName(),
			}
		} )

		panel:AddControl( "CheckBox", {
			["Label"] = "#pp_ssao.enable",
			["Command"] = pp_ssao:GetName()
		} )

		local combo_quality = panel:AddControl( "combobox", {
			["Label"] = "#pp_ssao.quality",
			["Command"] = pp_ssao_plus_quality:GetName(),
			["Options"] = {},
			["CVars"] = {
				pp_ssao_plus_quality:GetName(),
			},
			["Help"] = false,
		} )

		combo_quality:AddChoice( "#pp_ssao.verylow", {[ pp_ssao_plus_quality:GetName() ] = "1"}, false, nil )
		combo_quality:AddChoice( "#pp_ssao.low", {[ pp_ssao_plus_quality:GetName() ] = "2"}, false, nil )
		combo_quality:AddChoice( "#pp_ssao.medium", {[ pp_ssao_plus_quality:GetName() ] = "3"}, false, nil )
		combo_quality:AddChoice( "#pp_ssao.hight", {[ pp_ssao_plus_quality:GetName() ] = "4"}, false, nil )
		combo_quality:SetSortItems( false )
		combo_quality:ChooseOptionID( math.Clamp(pp_ssao_plus_quality:GetInt(), 1, #combo_quality.Choices) )

		panel:AddControl( "Slider", {
			["Label"] = "#pp_ssao.contrast",
			["Command"] = pp_ssao_plus_contrast:GetName(),
			["Min"] = tostring( pp_ssao_plus_contrast:GetMin() ),
			["Max"] = tostring( pp_ssao_plus_contrast:GetMax()/2 ),
			["Type"] = "Float",
			["Help"] = true
		} )

		panel:AddControl( "Slider", {
			["Label"] = "#pp_ssao.radius",
			["Command"] = pp_ssao_plus_radius:GetName(),
			["Min"] = tostring( pp_ssao_plus_radius:GetMin() ),
			["Max"] = tostring( pp_ssao_plus_radius:GetMax() ),
			["Type"] = "Float",
			["Help"] = true
		} )

		panel:AddControl( "Slider", {
			["Label"] = "#pp_ssao.bias",
			["Command"] = pp_ssao_plus_bias:GetName(),
			["Min"] = tostring( pp_ssao_plus_bias:GetMin() ),
			["Max"] = tostring( pp_ssao_plus_bias:GetMax() ),
			["Type"] = "Float",
			["Help"] = true
		} )

		panel:AddControl( "Slider", {
			["Label"] = "#pp_ssao.bias_offset",
			["Command"] = pp_ssao_plus_bias_offset:GetName(),
			["Min"] = tostring( pp_ssao_plus_bias_offset:GetMin() ),
			["Max"] = tostring( pp_ssao_plus_bias_offset:GetMax() ),
			["Type"] = "Float",
			["Help"] = true
		} )

		panel:AddControl( "Slider", {
			["Label"] = "#pp_ssao.scale",
			["Command"] = pp_ssao_plus_scale:GetName(),
			["Min"] = tostring( pp_ssao_plus_scale:GetMin() ),
			["Max"] = tostring( pp_ssao_plus_scale:GetMax() ),
			["Type"] = "Float",
			["Help"] = true
		} )

		panel:Help( "#pp_ssao.developer" )

		panel:AddControl( "CheckBox", {
			["Label"] = "#pp_ssao.translucent",
			["Command"] = pp_ssao_plus_translucent:GetName()
		} )

		panel:AddControl( "CheckBox", {
			["Label"] = "#pp_ssao.weapon",
			["Command"] = pp_ssao_plus_weapon:GetName(),
			["Help"] = true,
		} )

		panel:AddControl( "CheckBox", {
			["Label"] = "#pp_ssao.debug",
			["Command"] = pp_ssao_plus_debug:GetName()
		} )
	end
} )

local function InitSSAO()
	local screentexture = render.GetScreenEffectTexture()

	local linux = system.IsProton() or system.IsLinux() or render.GetDXLevel() == 92

	local size = pp_ssao_plus_scale:GetFloat()
	local w,h = ScrW() * size, ScrH() * size

	local ssao_rt = GetRenderTargetEx("_rt_SSAO", w,h,
	    --RT_SIZE_FULL_FRAME_BUFFER,
	    RT_SIZE_LITERAL,
	    MATERIAL_RT_DEPTH_NONE,
	    bit.bor(4,8,16,256,512,8388608),
	    0,
	    --linux and IMAGE_FORMAT_R32F or IMAGE_FORMAT_I8
	    IMAGE_FORMAT_RGBA8888
	)

	local ssao_mats = {
		Material("pp/pp_ssao_plus_very_low");
		Material("pp/pp_ssao_plus_low");
		Material("pp/pp_ssao_plus_medium");
		Material("pp/pp_ssao_plus_hight");
	}

	local ssao_plus_mat = ssao_mats[1]

	local function getSSAOMat(i)
		i = i or math.Clamp( math.Round( pp_ssao_plus_quality:GetInt() ), 1, #ssao_mats )
		ssao_plus_mat = ssao_mats[i] or ssao_mats[1]
	end

	getSSAOMat(i)

	local pp_ssao_v = Material("pp/ssao_blur_v")
	local pp_ssao_h = Material("pp/ssao_blur_h") 
	local ssao_radius = 1

	local function RenderSecondPassSSAO()
	   	render.OverrideBlend( true, BLEND_DST_COLOR, BLEND_ONE_MINUS_SRC_ALPHA, BLENDFUNC_ADD )
		render.SetMaterial(pp_ssao_v)
		render.DrawScreenQuad()
		render.OverrideBlend( false )
	end

	local t_0001 = {0,   0,   0,   1}

	local function RenderSSAO(viewSetup, viewProj, viewProjTr)
		if !shaderlib.CanDrawEffects(viewSetup) then return end

		viewSetup = viewSetup or render.GetViewSetup()
		viewProj = viewProj or shaderlib.GetViewProjMatrix(viewSetup)
		--viewProjTr = viewProjTr or shaderlib.GetViewProjMatrix(viewSetup):GetTransposed()
		ssao_plus_mat:SetMatrix("$INVVIEWPROJMAT", viewProj )

		local eyepos = EyePos()

		pp_ssao_v:SetFloat("$c3_x", eyepos.x)
		pp_ssao_v:SetFloat("$c3_y", eyepos.y)
		pp_ssao_v:SetFloat("$c3_z", eyepos.z)
		pp_ssao_h:SetFloat("$c3_x", eyepos.x)
		pp_ssao_h:SetFloat("$c3_y", eyepos.y)
		pp_ssao_h:SetFloat("$c3_z", eyepos.z)

		local F = -viewSetup.angles:Forward()
        local R =  viewSetup.angles:Right()
        local U = -viewSetup.angles:Up() 

        local mViewAng = Matrix({
            {R.x, R.y, R.z, 0},
            {U.x, U.y, U.z, 0},
            {F.x, F.y, F.z, 0},
            t_0001,
        })
		local mProj = shaderlib.GetProjMatrix(viewSetup)
        mProj:Mul(mViewAng)
        local invViewProj = mProj:GetInverse()

		pp_ssao_h:SetMatrix("$INVVIEWPROJMAT", invViewProj)
		pp_ssao_v:SetMatrix("$INVVIEWPROJMAT", invViewProj)

		cam.Start2D()
			render.UpdateScreenEffectTexture()
			render.CopyRenderTargetToTexture(screentexture)

		    render.PushRenderTarget(ssao_rt)
		    	render.Clear(255,0,0,255)
				render.SetMaterial(ssao_plus_mat)
			    render.DrawScreenQuad()

				render.SetMaterial(pp_ssao_h)
				render.DrawScreenQuad()
		   	render.PopRenderTarget()

		   	RenderSecondPassSSAO()
		cam.End2D()
	end

	local function getSSAOHook(state)
		return (state or pp_ssao_plus_translucent:GetBool()) and "PostDrawReconstructionPreEffects" or "PreDrawEffects"
	end
	
	HOOK_SSAO = getSSAOHook()
	
	local function CalcSSAORadius(radius, distance)
		radius = radius or pp_ssao_plus_radius:GetFloat()
		distance = distance or pp_ssao_plus_bias_offset:GetFloat()

		local g_rrd = (radius * radius * distance)
		ssao_radius = radius
		
		ssao_plus_mat:SetFloat("$c1_x", radius)
		ssao_plus_mat:SetFloat("$c3_x", 1/g_rrd)
	end
	
	local function InitSSAOParams()
		if !ssao_plus_mat then getSSAOMat(i) end

		ssao_plus_mat:SetFloat("$c0_x", pp_ssao_plus_bias:GetFloat())
		ssao_plus_mat:SetFloat("$c2_x", pp_ssao_plus_contrast:GetFloat())

		CalcSSAORadius(pp_ssao_plus_radius:GetFloat())
	end

	local function removeHooks()
		hook.Remove("PostDrawReconstructionPreEffects",shaderName)
		hook.Remove("PreDrawEffects",shaderName)
		hook.Remove("HUDPaint", shaderName)
	end

	local function EnableDebugMode()
		hook.Add("HUDPaint", shaderName, function()
			render.Clear(255,255,255,255)
			render.SetMaterial(pp_ssao_v)
			render.DrawScreenQuad()
		end)
	end

	local function EnableSSAO()
		if !GSHADER then
			LocalPlayer():ChatPrint( "(Missing addon GShader library) Please install GShader library to correctly work of SSAO https://steamcommunity.com/sharedfiles/filedetails/?id=3542644649." )
			return
		end

		if !GetConVar("r_shaderlib"):GetBool() then  RunConsoleCommand("r_shaderlib", 1) end
		if !GetConVar("r_shaderlib_depthbuffer"):GetBool() then  RunConsoleCommand("r_shaderlib_depthbuffer", 1) end

		removeHooks()

		InitSSAOParams()

		if pp_ssao_plus_weapon:GetBool() then
			hook.Add("PreDrawEffects", shaderName, function() 
				cam.Start2D()
					render.SetStencilEnable(true)

					render.SetStencilPassOperation(STENCIL_KEEP)
					render.SetStencilFailOperation(STENCIL_KEEP)
					render.SetStencilZFailOperation(STENCIL_KEEP)
					render.SetStencilCompareFunction(STENCIL_EQUAL)

					render.SetStencilReferenceValue(STENCIL_WEAPON)

					RenderSecondPassSSAO()

					render.SetStencilEnable(false)
				cam.End2D()
			end)
		end

		hook.Add(HOOK_SSAO, shaderName, function(viewSetup, viewProj) 
			RenderSSAO(viewSetup, viewProj)
		end)

		if pp_ssao_plus_debug:GetBool() then
			EnableDebugMode()
		end
	end

	cvars.AddChangeCallback( pp_ssao:GetName(), function( convar_name, _, identifier )
		local enabled = identifier == "1"

		if enabled then
			EnableSSAO()
		else
			removeHooks()
		end
	end, shaderName )

	cvars.AddChangeCallback( pp_ssao_plus_quality:GetName(), function( convar_name, _, identifier )
		getSSAOMat( math.Clamp( math.Round( tonumber(identifier ) ) , 1, #ssao_mats) )
		InitSSAOParams()
	end, shaderName )

	cvars.AddChangeCallback( pp_ssao_plus_bias:GetName(), function( convar_name, _, identifier )
		ssao_plus_mat:SetFloat("$c0_x", identifier)
	end, shaderName )

	cvars.AddChangeCallback( pp_ssao_plus_bias_offset:GetName(), function( convar_name, _, identifier )
		CalcSSAORadius(nil, tonumber(identifier))
	end, shaderName )

	cvars.AddChangeCallback( pp_ssao_plus_contrast:GetName(), function( convar_name, _, identifier )
		ssao_plus_mat:SetFloat("$c2_x", identifier)
	end, shaderName )

	cvars.AddChangeCallback( pp_ssao_plus_radius:GetName(), function( convar_name, _, identifier )
		local ssao_radius = tonumber(identifier)
		CalcSSAORadius(ssao_radius)
	end, shaderName )

	cvars.AddChangeCallback( pp_ssao_plus_translucent:GetName(), function( convar_name, _, identifier )
		local enabled = identifier == "1"

		HOOK_SSAO = getSSAOHook(enabled)
		EnableSSAO()
	end, shaderName )

	cvars.AddChangeCallback( pp_ssao_plus_weapon:GetName(), function( convar_name, _, identifier )
		EnableSSAO()
	end, shaderName )

	cvars.AddChangeCallback( pp_ssao_plus_debug:GetName(), function( convar_name, _, identifier )
		local enabled = identifier == "1"

		if enabled and pp_ssao:GetBool() then
			EnableDebugMode()
		else
			hook.Remove("HUDPaint", shaderName)
		end
	
	end, shaderName )

	
	timer.Simple(0.1, function()
		InitSSAOParams()
		if pp_ssao:GetBool() then EnableSSAO() end
	end)

	SSAO_INITED = true
end

if SSAO_INITED then
	InitSSAO()
end

hook.Add("PostCEFCodecFixStatus", shaderName, InitSSAO)
