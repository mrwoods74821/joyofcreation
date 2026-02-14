local function TJOCR_Options_Nextbots(panel)
local ply = LocalPlayer()
if !IsValid(ply) || !ply:IsAdmin() then return end
local desc = vgui.Create("DLabel") -- You can remove this if you want
desc:SetText( [[The Joy Of Creation: Reborn Nextbots - Settings Panel]] ) -- You can remove this if you want
desc:SetWrap(true) -- You can remove this if you want
desc:SetAutoStretchVertical(true) -- You can remove this if you want
desc:SetFont( "HudSelectionText" ) -- You can remove this if you want
desc:SetTextColor(Color(0, 111, 204)) -- You can remove this if you want -- Set the color of the text "The Joy Of Creation: Reborn Nextbots - Settings Panel"
panel:AddItem(desc) -- You can remove this if you want
panel:Help( "" ) -- You can remove this if you want
panel:CheckBox( "Should Freddy be faster?", "tjocr_nextbots_fast_freddy" )
panel:ControlHelp( "Make Freddy run faster" )
end

hook.Add("PopulateToolMenu", "Lynch_TJOCR_Options_Nextbots", function()
spawnmenu.AddToolMenuOption("DrGBase", "The Joy Of Creation: Reborn Nextbots", "TJOCROptionsNextbots", "Options", "", "", TJOCR_Options_Nextbots)
end)


	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
