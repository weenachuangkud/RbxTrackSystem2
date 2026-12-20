local RunService = game:GetService("RunService")
local ReplicatedFirst = game:GetService("ReplicatedFirst")

local TypeDef = require(script.TypeDefinitions)
local Simulation = require(script.Simulation)
local DispatcherModule = script:WaitForChild("TrackVMs")

local module = {}

local ActiveSimulation = nil
local SimulationMode: string? = nil

local ParallelDispatcher = nil
local ParallelContextConnection: RBXScriptConnection? = nil
local ParallelTrackOwners: { [number]: number } = {}
local ParallelWorkerErrors: { [number]: boolean } = {}

local NextParallelID = 0
local NextWorkerIndex = 0

local TracksFolder: Folder? = nil

local PARALLEL_PARENT = ReplicatedFirst
local DISPATCHER_NAME = "RbxTrackSystem2Dispatcher"
local VM_CONTAINER_NAME = "RbxTrackSystem2Workers"
local VM_NAME = "ClientVM"

local function GetTracksFolder(): Folder
	if TracksFolder and TracksFolder.Parent then
		return TracksFolder
	end

	local folder = workspace.Terrain:FindFirstChild("Tracks")
	if folder and folder:IsA("Folder") then
		TracksFolder = folder
		return folder
	end

	folder = Instance.new("Folder")
	folder.Name = "Tracks"
	folder.Parent = workspace.Terrain

	TracksFolder = folder
	return folder
end

local function UpdateParallelContext()
	if not ParallelDispatcher then
		return
	end

	local camera = workspace.CurrentCamera
	local cameraPosition = if camera then camera.CFrame.Position else nil
	local lowQuality = UserSettings().GameSettings.SavedQualityLevel == Enum.SavedQualitySetting.QualityLevel1

	ParallelDispatcher:DispatchAll("UpdateContext", cameraPosition, lowQuality)
end

local function InitParallel(workerCount: number)
	assert(RunService:IsClient(), "TrackRenderer is a client-side renderer")

	local dispatcherClone = DispatcherModule:Clone()

	-- The embedded LocalScript is only a worker template. Keep it disabled
	-- while the dispatcher module itself is under ReplicatedFirst.
	local controllerTemplate = dispatcherClone:FindFirstChild(VM_NAME)
	if controllerTemplate and controllerTemplate:IsA("LocalScript") then
		controllerTemplate.Enabled = false
	end

	dispatcherClone.Parent = PARALLEL_PARENT
	dispatcherClone.Name = DISPATCHER_NAME

	local newDispatcher = require(dispatcherClone)
	newDispatcher.Init(PARALLEL_PARENT, VM_CONTAINER_NAME, VM_NAME)

	local data = {
		TrackSimulationModule = script:WaitForChild("ParallelSimulation"),
		TracksFolder = GetTracksFolder(),
	}

	ParallelDispatcher = newDispatcher.new(workerCount, data, function(eventName: string, ...)
		if eventName == "TrackError" then
			local ID, phase, message = ...

			if phase == "Create" then
				ParallelTrackOwners[ID] = nil
			end

			if not ParallelWorkerErrors[ID] then
				ParallelWorkerErrors[ID] = true
				warn(("[TrackRenderer] Worker failed during %s for track %s: %s"):format(
					tostring(phase),
					tostring(ID),
					tostring(message)
				))
			end
		end
	end)

	UpdateParallelContext()
	ParallelContextConnection = RunService.PreSimulation:Connect(UpdateParallelContext)
end

local function ValidateUpdateData(data: TypeDef.TrackUpdateData)
	assert(type(data) == "table", "UpdateData expects a table containing ID")
	assert(type(data.ID) == "number", "UpdateData requires a numeric ID")

	if data.Speed ~= nil then
		assert(type(data.Speed) == "number", "Speed must be a number")
	end

	if data.LODDistance ~= nil then
		assert(type(data.LODDistance) == "number", "LODDistance must be a number")
	end

	if data.GroundCheckDistance ~= nil then
		assert(type(data.GroundCheckDistance) == "number" and data.GroundCheckDistance >= 0, "GroundCheckDistance must be a non-negative number")
	end

	if data.GroundCheckHeight ~= nil then
		assert(type(data.GroundCheckHeight) == "number", "GroundCheckHeight must be a number")
	end

	if data.IsActive ~= nil then
		assert(type(data.IsActive) == "boolean", "IsActive must be a boolean")
	end

	if data.ForceLOD ~= nil then
		assert(type(data.ForceLOD) == "boolean", "ForceLOD must be a boolean")
	end
end

function module.NewSettings(): TypeDef.TrackSettings
	return {
		TrackModel = nil,
		TrackLength = 100,
		TreadMode = "BulkMoveTo",
		TrackOffset = 0,
		GroundCheck = false,
		GroundCheckDistance = 5,
		GroundCheckHeight = 0.1,
		GroundCheckDebug = false,
		GroundOffset = 0.1,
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

		if mode == "Parallel" and settings and settings.WorkerCount ~= nil then
			local initializedWorkerCount = #ParallelDispatcher.Threads
			if settings.WorkerCount ~= initializedWorkerCount then
				warn("[TrackRenderer] Already initialized with " .. initializedWorkerCount .. " workers; ignoring the new worker count.")
			end
		end

		return
	end

	if mode == "Parallel" then
		local workerCount = if settings and settings.WorkerCount ~= nil then settings.WorkerCount else 4
		assert(
			type(workerCount) == "number" and workerCount >= 1 and workerCount % 1 == 0,
			"WorkerCount must be a positive integer"
		)

		InitParallel(workerCount)
		ActiveSimulation = ParallelDispatcher
	else
		Simulation.Init()
		ActiveSimulation = Simulation
	end

	SimulationMode = mode
end

function module.new(trackSettings: TypeDef.TrackSettings, wheels: { Instance }): TypeDef.TrackHandle
	assert(ActiveSimulation, "Call TrackRenderer.Init() before creating tracks")
	assert(
		trackSettings.TreadMode == nil
			or trackSettings.TreadMode == "BulkMoveTo"
			or trackSettings.TreadMode == "Motor6D",
		"TrackSettings.TreadMode must be 'BulkMoveTo' or 'Motor6D'"
	)

	if SimulationMode == "Parallel" then
		assert(
			trackSettings.TreadMode ~= "Motor6D",
			"TrackSettings.TreadMode 'Motor6D' is only supported by Serial simulation"
		)

		NextParallelID += 1
		NextWorkerIndex = NextWorkerIndex % #ParallelDispatcher.Threads + 1

		local ID = NextParallelID
		local workerIndex = NextWorkerIndex

		ParallelTrackOwners[ID] = workerIndex
		ParallelDispatcher.Threads[workerIndex]:SendMessage("CreateTrack", ID, trackSettings, wheels)

		return {
			ID = ID,
		}
	end

	local trackData = Simulation.AddTrack(trackSettings, wheels)
	return {
		ID = trackData.ID,
	}
end

function module.UpdateData(data: TypeDef.TrackUpdateData): boolean
	assert(ActiveSimulation, "Call TrackRenderer.Init() before updating tracks")

	if SimulationMode == "Parallel" then
		ValidateUpdateData(data)

		local workerIndex = ParallelTrackOwners[data.ID]
		if not workerIndex then
			return false
		end

		ParallelDispatcher.Threads[workerIndex]:SendMessage("UpdateTrack", data)
		return true
	end

	return Simulation.UpdateData(data)
end

function module.Destroy(trackDataOrID: TypeDef.TrackHandle | number): boolean
	assert(ActiveSimulation, "Call TrackRenderer.Init() before destroying tracks")

	if SimulationMode == "Parallel" then
		local ID = if type(trackDataOrID) == "table" then trackDataOrID.ID else trackDataOrID
		assert(type(ID) == "number", "Destroy expects a track handle or numeric ID")

		local workerIndex = ParallelTrackOwners[ID]
		if not workerIndex then
			return false
		end

		ParallelDispatcher.Threads[workerIndex]:SendMessage("DestroyTrack", ID)

		ParallelTrackOwners[ID] = nil
		ParallelWorkerErrors[ID] = nil

		return true
	end

	return Simulation.Destroy(trackDataOrID)
end

function module.Deinit()
	if not ActiveSimulation then
		return
	end

	if SimulationMode == "Parallel" then
		if ParallelContextConnection then
			ParallelContextConnection:Disconnect()
			ParallelContextConnection = nil
		end

		ParallelDispatcher:Destroy(true)
		ParallelDispatcher = nil

		table.clear(ParallelTrackOwners)
		table.clear(ParallelWorkerErrors)

		NextParallelID = 0
		NextWorkerIndex = 0
	else
		Simulation.Deinit()
	end

	ActiveSimulation = nil
	SimulationMode = nil
	TracksFolder = nil
end

return module

