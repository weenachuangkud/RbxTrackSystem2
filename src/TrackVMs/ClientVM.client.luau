local Actor = script:GetActor()
assert(Actor, "ClientVM must be parented to an Actor")

local Simulation = nil
local Output: BindableEvent? = nil

Actor:BindToMessage("Init", function(data)
	local success, result = pcall(function()
		Simulation = require(data.TrackSimulationModule)
		Output = script.Parent:WaitForChild("Output") :: BindableEvent
		Simulation.Init(data.TracksFolder, Output)
	end)

	if not success then
		local output = script.Parent:FindFirstChild("Output")
		if output and output:IsA("BindableEvent") then
			output:Fire("TrackError", 0, "Init", tostring(result))
		end
	end
end)

Actor:BindToMessage("UpdateContext", function(cameraPosition: Vector3?, lowQuality: boolean)
	if Simulation then
		Simulation.UpdateContext(cameraPosition, lowQuality)
	end
end)

Actor:BindToMessage("CreateTrack", function(ID: number, settings, wheels: { Instance })
	if not Simulation then
		return
	end

	local success, result = pcall(Simulation.AddTrack, ID, settings, wheels)
	if not success and Output then
		Output:Fire("TrackError", ID, "Create", tostring(result))
	end
end)

Actor:BindToMessage("UpdateTrack", function(data)
	if not Simulation then
		return
	end

	local success, result = pcall(Simulation.UpdateData, data)
	if not success and Output then
		Output:Fire("TrackError", data.ID, "Update", tostring(result))
	end
end)

Actor:BindToMessage("DestroyTrack", function(ID: number)
	if Simulation then
		Simulation.Destroy(ID)
	end
end)

Actor:BindToMessage("Destroy", function()
	if Simulation then
		Simulation.DestroyAll()
	end

	script.Parent:Destroy()
end)
