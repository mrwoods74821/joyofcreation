if SERVER then
	util.AddNetworkString("tjocrjumpscares")
	util.AddNetworkString("melee")
end
if CLIENT then

	
	net.Receive("tjocrjumpscares", function()
		local ply = LocalPlayer()
		local ent = net.ReadEntity()
		local hookname = 'tjocr_playercam_' .. math.Rand(100, 200)

		hook.Add('CalcView', hookname, function(ply, pos, angles, fov)
	
			if not IsValid(ply) or not ply:Alive() or not IsValid(ent) then
				hook.Remove('CalcView', hookname)
				return
			end	
			local cam = ent:GetAttachment(ent:LookupAttachment('camera'))
			return {
				origin = cam.Pos,
				angles = cam.Ang,
				fov = 80,
				drawviewer = false
			}
		end)
	end)
end