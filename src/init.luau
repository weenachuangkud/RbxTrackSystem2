local TypeDef = require(script.TypeDefinitions)
local Simulation = require(script.Simulation)

local module = {}

function module.NewSettings(): TypeDef.TrackSettings
	return {
		TrackModel = nil,
		TrackLength = 100,
		LowDetailPartWidth = 1,
		LowDetailPartHeight = 1,
		MiddleTrack = nil,
	}
end

function module.Init()
	Simulation.Init()
end

function module.new(trackSettings: TypeDef.TrackSettings, wheels: { Instance })
	return Simulation.AddTrack(trackSettings, wheels)
end

function module.UpdateData(data)
	return Simulation.UpdateData(data)
end

function module.Destroy(trackOrID)
	return Simulation.Destroy(trackOrID)
end

return module
