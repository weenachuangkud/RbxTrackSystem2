local TypeDef = require(script.TypeDefinitions)
local Simulation = require(script.Simulation)
local ParallelController = require(script.ParallelController)

local module = {}

local ActiveSimulation = nil
local SimulationMode: string? = nil

function module.NewSettings(): TypeDef.TrackSettings
	return {
		TrackModel = nil,
		TrackLength = 100,
		LowDetailPartWidth = 1,
		LowDetailPartHeight = 1,
		MiddleTrack = nil,
	}
end

function module.Init(settings: TypeDef.InitSettings?)
	local mode = if settings and settings.SimulationMode then settings.SimulationMode else (SimulationMode or "Serial")

	assert(mode == "Serial" or mode == "Parallel", "SimulationMode must be 'Serial' or 'Parallel'")

	if ActiveSimulation then
		assert(SimulationMode == mode, "TrackRenderer is already initialized with a different SimulationMode")
		return
	end

	if mode == "Parallel" then
		ParallelController.Init(settings)
		ActiveSimulation = ParallelController
	else
		Simulation.Init()
		ActiveSimulation = Simulation
	end

	SimulationMode = mode
end

function module.new(trackSettings: TypeDef.TrackSettings, wheels: { Instance }): TypeDef.TrackHandle
	assert(ActiveSimulation, "Call TrackRenderer.Init() before creating tracks")

	if SimulationMode == "Parallel" then
		return ParallelController.AddTrack(trackSettings, wheels)
	end

	local trackData = Simulation.AddTrack(trackSettings, wheels)
	return {
		ID = trackData.ID,
	}
end

function module.UpdateData(data: TypeDef.TrackUpdateData): boolean
	assert(ActiveSimulation, "Call TrackRenderer.Init() before updating tracks")
	return ActiveSimulation.UpdateData(data)
end

function module.Destroy(trackDataOrID: TypeDef.TrackHandle | number): boolean
	assert(ActiveSimulation, "Call TrackRenderer.Init() before destroying tracks")
	return ActiveSimulation.Destroy(trackDataOrID)
end

return module
