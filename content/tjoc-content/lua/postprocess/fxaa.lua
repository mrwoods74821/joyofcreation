

local shaderName = "FXAA"

local r_fxaa = CreateClientConVar( "r_fxaa", "0", true, false, "Enable/Disable FXAA.", 0, 1 )
local r_fxaa_debug_show = CreateClientConVar( "r_fxaa_debug_show", "0", trfalsefalseue, false, "FXAA SHOW CHANGES.", 0, 1 )

list.Set( "PostProcess", "#r_fxaa.name", {
	["icon"] = "gui/postprocess/fxaa.jpg",
	["convar"] = r_fxaa:GetName(),
	["category"] = "#shaders_pp",
	["cpanel"] = function( panel )
		panel:AddControl( "ComboBox", {
			["MenuButton"] = 1,
			["Folder"] = "fxaa",
			["Options"] = {
				[ "#preset.default" ] = {
					[ r_fxaa:GetName() ] = r_fxaa:GetDefault(),
					[ r_fxaa_debug_show:GetName() ] = r_fxaa_debug_show:GetDefault(),
				}
			},
			["CVars"] = {
				r_fxaa:GetName(),
				r_fxaa_debug_show:GetName(),
			}
		} )

		panel:AddControl( "CheckBox", {
			["Label"] = "#r_fxaa.enable",
			["Command"] = r_fxaa:GetName()
		} )

		panel:AddControl( "CheckBox", {
			["Label"] = "#r_fxaa.debug_show",
			["Command"] = r_fxaa_debug_show:GetName()
		} )


	end
} )

local screentexture = render.GetScreenEffectTexture()
local fxaa_mat = Material("pp/pp_fxaa")

local COMPARE_FXAA
local color_0_255_0 = Color( 0, 255, 0, 255 )
local color_0_255_255 = Color( 0, 255, 255, 255 )

local function EnableFXAA()
	hook.Add("PostDrawEffects", shaderName, function()
		render.UpdateScreenEffectTexture()
		render.CopyRenderTargetToTexture(screentexture)

		render.SetMaterial(fxaa_mat)

		if COMPARE_FXAA then
	        local x,y = gui.MousePos()

	        render.SetScissorRect( 0,0,x,ScrH(), true ) 
	            render.DrawScreenQuad()
	        render.SetScissorRect( 0, 0, 0, 0, false )

	        surface.SetDrawColor(Color(255,0,0))
	        surface.DrawLine(x, 0, x, ScrH() )

	        draw.DrawText("FXAA", "BudgetLabel", math.Clamp(100, 0,x-10), 50,color_0_255_0, TEXT_ALIGN_RIGHT)
	        draw.DrawText("DEFAULT", "BudgetLabel", math.Clamp(ScrW() - 100, x + 10, ScrW()), 50, color_0_255_255, TEXT_ALIGN_LEFT)
	    else
	    	render.DrawScreenQuad()
	    end

	end )
end

if r_fxaa:GetBool() then EnableFXAA() end

cvars.AddChangeCallback( r_fxaa:GetName(), function( convar_name, _, identifier )
	local enabled = identifier == "1"

	if enabled then
		EnableFXAA()
	else
		hook.Remove("PostDrawEffects", shaderName)
	end
end, shaderName )

cvars.AddChangeCallback( r_fxaa_debug_show:GetName(), function( convar_name, _, identifier )
	COMPARE_FXAA = identifier == "1"
end, shaderName )

