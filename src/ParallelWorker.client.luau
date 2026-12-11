local actor = script:GetActor()
assert(actor, "ParallelWorker must be parented to an Actor")

local Simulation = require(script.Parent.ParallelSimulation)

actor:BindToMessage("Command", function(command)
	if command.Kind == "Init" then
		Simulation.Init(command.Context, command.TracksFolder)
		return
	end

	if command.Kind == "Create" then
		local success, result = pcall(
			Simulation.AddTrack,
			command.ID,
			command.TrackSettings,
			command.WheelParts,
			command.Output
		)

		if not success then
			command.Output.Error = tostring(result)
			command.Output.Count = 0
			command.Output.Initialized = false
		end

		return
	end

	if command.Kind == "Update" then
		local success, result = pcall(Simulation.UpdateData, command.Data)
		if not success then
			local output = command.Output
			if output then
				output.Error = tostring(result)
			end
		end
		return
	end

	if command.Kind == "Destroy" then
		Simulation.Destroy(command.ID)
	end
end)

actor:SetAttribute("Ready", true)
