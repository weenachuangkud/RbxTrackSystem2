local actor = script:GetActor()
assert(actor, "ParallelWorker must be parented to an Actor")

local Simulation = require(script.Parent.ParallelSimulation)

actor:BindToMessage("Command", function(kind, first, second, third, fourth)
	if kind == "Init" then
		Simulation.Init(first, second)
		return
	end

	if kind == "Create" then
		local output = fourth
		local success, result = pcall(
			Simulation.AddTrack,
			first,
			second,
			third,
			output
		)

		if not success then
			output.Error = tostring(result)
			output.Count = 0
			output.Initialized = false
		end

		return
	end

	if kind == "Update" then
		local data = first
		local output = second
		local success, result = pcall(Simulation.UpdateData, data)

		if not success and output then
			output.Error = tostring(result)
		end

		return
	end

	if kind == "Destroy" then
		Simulation.Destroy(first)
	end
end)

actor:SetAttribute("Ready", true)
