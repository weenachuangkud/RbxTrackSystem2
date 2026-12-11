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

function module.new(trackSettings: TypeDef.TrackSettings, wheels: { Instance }): TypeDef.TrackData
	return Simulation.AddTrack(trackSettings, wheels)
end

function module.UpdateData(data: TypeDef.TrackUpdateData): boolean
	return Simulation.UpdateData(data)
end

function module.Destroy(trackDataOrID: TypeDef.TrackData | number): boolean
	return Simulation.Destroy(trackDataOrID)
end

return module
