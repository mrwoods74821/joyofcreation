-- Server-side Camera System Logic
JOC = JOC or {}
JOC.CameraUser = nil -- The player currently using the cameras
JOC.CurrentCameraView = 0 -- The currently active camera channel

util.AddNetworkString("JOC_Camera_RequestEnter")
util.AddNetworkString("JOC_Camera_Allowed")
util.AddNetworkString("JOC_Camera_RequestExit")
util.AddNetworkString("JOC_Camera_ForceExit")
util.AddNetworkString("JOC_Camera_UpdateView")

local interactDist = 200 -- Keep slightly larger than client's 180 for latency tolerance
local monitorPos = Vector( 127.133072, 36.621956, 71.230270 ) -- Same as cl_camera.lua

-- Handle Enter Request
net.Receive("JOC_Camera_RequestEnter", function(len, ply)
    if not IsValid(ply) then return end
    
    -- Block if cameras are disabled (fail state)
    if JOC.FailStateTriggered then return end
    
    -- Check distance
    if ply:GetPos():Distance(monitorPos) > interactDist then
        return
    end

    -- Check if someone else is using it
    if IsValid(JOC.CameraUser) and JOC.CameraUser ~= ply then
        ply:ChatPrint("The monitoring station is currently in use.")
        return 
    end

    -- Grant access
    JOC.CameraUser = ply
    
    net.Start("JOC_Camera_Allowed")
    net.WriteInt(JOC.CurrentCameraView, 4)
    net.Send(ply)
    
    -- Lock player movement/status if needed (optional, client handles most locking)
    ply:SetNWBool("JOC_UsingCameras", true)
end)

-- Sync view changes to the server
net.Receive("JOC_Camera_UpdateView", function(len, ply)
    if JOC.CameraUser == ply then
        JOC.CurrentCameraView = net.ReadInt(4)
    end
end)

-- Handle Exit Request
net.Receive("JOC_Camera_RequestExit", function(len, ply)
    if JOC.CameraUser == ply then
        JOC.CameraUser = nil
        ply:SetNWBool("JOC_UsingCameras", false)
    end
end)

-- Handle Cleanup on Disconnect
hook.Add("PlayerDisconnected", "JOC_Camera_Cleanup", function(ply)
    if JOC.CameraUser == ply then
        JOC.CameraUser = nil
    end
end)

-- Handle Cleanup on Death
hook.Add("PlayerDeath", "JOC_Camera_DeathCleanup", function(ply)
    if JOC.CameraUser == ply then
        JOC.CameraUser = nil
        ply:SetNWBool("JOC_UsingCameras", false)
        
        -- Force client to exit if they respawn quickly
        net.Start("JOC_Camera_ForceExit")
        net.Send(ply)
    end
end)
