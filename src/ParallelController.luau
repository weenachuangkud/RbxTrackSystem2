local ReplicatedFirst = game:GetService("ReplicatedFirst")
local RunService = game:GetService("RunService")

local module = {}

local Connection: RBXScriptConnection? = nil
local TracksFolder: Folder? = nil
local WorkerContainer: Folder? = nil

local Context = SharedTable.new({
	HasCamera = false,
	CameraPosition = Vector3.zero,
	LowQuality = false,
})

local Workers = {}
local WorkerLoads = {}
local TrackByID = {}

local NextID = 0
local NextWorker = 0

local MoveParts: { BasePart } = {}
local MoveCFrames: { CFrame } = {}
local MoveCount = 0
local PreviousMoveCount = 0

local function GetTracksFolder(): Folder
	local folder = workspace.Terrain:FindFirstChild("Tracks")
	if folder and folder:IsA("Folder") then
		return folder
	end

	folder = Instance.new("Folder")
	folder.Name = "Tracks"
	folder.Parent = workspace.Terrain
	return folder
end

local function GetWorkerContainer(): Folder
	local name = "RbxTrackSystem2Workers"
	local suffix = 1

	while ReplicatedFirst:FindFirstChild(name) do
		name = "RbxTrackSystem2Workers_" .. tostring(suffix)
		suffix += 1
	end

	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = ReplicatedFirst
	return folder
end

local function CreateWorker(index: number): Actor
	local actor = Instance.new("Actor")
	actor.Name = "TrackWorker_" .. tostring(index)

	script.Parent.Utils:Clone().Parent = actor
	script.Parent.TypeDefinitions:Clone().Parent = actor
	script.Parent.ParallelSimulation:Clone().Parent = actor

	local workerScript = script.Parent.ParallelWorker:Clone()
	workerScript.Disabled = true
	workerScript.Parent = actor

	actor.Parent = WorkerContainer
	workerScript.Disabled = false

	while actor:GetAttribute("Ready") ~= true do
		task.wait()
	end

	actor:SendMessage("Command", {
		Kind = "Init",
		Context = Context,
		TracksFolder = TracksFolder,
	})

	return actor
end

local function GetTrackRoot(trackInstance: Instance): BasePart?
	if trackInstance:IsA("BasePart") then
		return trackInstance
	end

	local main = trackInstance:FindFirstChild("Main", true)
	if main and main:IsA("BasePart") then
		return main
	end

	return nil
end

local function RefreshParts(trackRecord): boolean
	local output = trackRecord.Output
	local trackFolder = TracksFolder:FindFirstChild(tostring(trackRecord.ID))

	if not trackFolder then
		return false
	end

	local parts = {}
	local treadCount = output.TreadCount or 0
	local hasMiddle = output.HasMiddle == true

	for segment = 1, treadCount do
		local treadInstance = trackFolder:FindFirstChild("trackpart_" .. tostring(segment))
		if not treadInstance then
			return false
		end

		local treadRoot = GetTrackRoot(treadInstance)
		if not treadRoot then
			return false
		end

		table.insert(parts, treadRoot)

		if hasMiddle then
			local middleInstance = trackFolder:FindFirstChild("middletrack_" .. tostring(segment))
			if not middleInstance then
				return false
			end

			local middleRoot = GetTrackRoot(middleInstance)
			if not middleRoot then
				return false
			end

			table.insert(parts, middleRoot)
		end
	end

	trackRecord.Parts = parts
	trackRecord.PartsVersion = output.PartsVersion
	return true
end

local function AppendMove(part: BasePart, targetCFrame: CFrame)
	if not part.Parent then
		return
	end

	MoveCount += 1
	MoveParts[MoveCount] = part
	MoveCFrames[MoveCount] = targetCFrame
end

local function UpdateTracks()
	local camera = workspace.CurrentCamera
	Context.HasCamera = camera ~= nil
	Context.CameraPosition = if camera then camera.CFrame.Position else Vector3.zero
	Context.LowQuality = UserSettings().GameSettings.SavedQualityLevel == Enum.SavedQualitySetting.QualityLevel1

	MoveCount = 0

	for _, trackRecord in pairs(TrackByID) do
		local output = trackRecord.Output

		if output.Error then
			if not trackRecord.ErrorWarned then
				warn(("TrackRenderer parallel worker failed for track %d: %s"):format(
					trackRecord.ID,
					tostring(output.Error)
				))
				trackRecord.ErrorWarned = true
			end
			continue
		end

		if output.Initialized and trackRecord.PartsVersion ~= output.PartsVersion then
			RefreshParts(trackRecord)
		end

		local version = output.Version or 0
		local count = output.Count or 0

		if version <= 0 or count <= 0 or #trackRecord.Parts == 0 then
			continue
		end

		local partCount = math.min(count, #trackRecord.Parts)
		local cframes = table.create(partCount)
		local valid = true

		for index = 1, partCount do
			local targetCFrame = output[index]
			if typeof(targetCFrame) ~= "CFrame" then
				valid = false
				break
			end

			cframes[index] = targetCFrame
		end

		if not valid or output.Version ~= version then
			continue
		end

		for index = 1, partCount do
			AppendMove(trackRecord.Parts[index], cframes[index])
		end
	end

	for index = MoveCount + 1, PreviousMoveCount do
		MoveParts[index] = nil
		MoveCFrames[index] = nil
	end

	PreviousMoveCount = MoveCount

	if MoveCount > 0 then
		workspace:BulkMoveTo(
			MoveParts,
			MoveCFrames,
			Enum.BulkMoveMode.FireCFrameChanged
		)
	end
end

function module.Init(settings)
	if Connection then
		return
	end

	assert(RunService:IsClient(), "TrackRenderer is a client-side renderer")

	local workerCount = if settings and settings.WorkerCount ~= nil then settings.WorkerCount else 4
	assert(type(workerCount) == "number" and workerCount >= 1 and workerCount % 1 == 0, "WorkerCount must be a positive integer")
	assert(workerCount <= 16, "WorkerCount cannot exceed 16")

	TracksFolder = GetTracksFolder()
	WorkerContainer = GetWorkerContainer()

	for index = 1, workerCount do
		Workers[index] = CreateWorker(index)
		WorkerLoads[index] = 0
	end

	Connection = RunService.RenderStepped:Connect(UpdateTracks)
end

function module.AddTrack(trackSettings, wheelParts: { Instance }): { ID: number }
	assert(Connection, "Call TrackRenderer.Init() before creating tracks")

	NextID += 1
	NextWorker = NextWorker % #Workers + 1

	local workerIndex = NextWorker
	local output = SharedTable.new({
		Version = 0,
		Count = 0,
		PartsVersion = 0,
		TreadCount = 0,
		HasMiddle = false,
		Initialized = false,
		Destroyed = false,
	})

	local trackRecord = {
		ID = NextID,
		WorkerIndex = workerIndex,
		Output = output,
		Parts = {},
		PartsVersion = -1,
		ErrorWarned = false,
	}

	TrackByID[NextID] = trackRecord
	WorkerLoads[workerIndex] += 1

	Workers[workerIndex]:SendMessage("Command", {
		Kind = "Create",
		ID = NextID,
		TrackSettings = trackSettings,
		WheelParts = wheelParts,
		Output = output,
	})

	return {
		ID = NextID,
	}
end

function module.UpdateData(data): boolean
	assert(type(data) == "table", "UpdateData expects a table containing ID")
	assert(type(data.ID) == "number", "UpdateData requires a numeric ID")

	local trackRecord = TrackByID[data.ID]
	if not trackRecord then
		return false
	end

	if data.Speed ~= nil then
		assert(type(data.Speed) == "number", "Speed must be a number")
	end
	if data.LODDistance ~= nil then
		assert(type(data.LODDistance) == "number", "LODDistance must be a number")
	end
	if data.IsActive ~= nil then
		assert(type(data.IsActive) == "boolean", "IsActive must be a boolean")
	end
	if data.ForceLOD ~= nil then
		assert(type(data.ForceLOD) == "boolean", "ForceLOD must be a boolean")
	end

	Workers[trackRecord.WorkerIndex]:SendMessage("Command", {
		Kind = "Update",
		Data = data,
		Output = trackRecord.Output,
	})

	return true
end

function module.Destroy(trackDataOrID): boolean
	local ID = if type(trackDataOrID) == "table" then trackDataOrID.ID else trackDataOrID
	assert(type(ID) == "number", "Destroy expects a track handle or numeric ID")

	local trackRecord = TrackByID[ID]
	if not trackRecord then
		return false
	end

	Workers[trackRecord.WorkerIndex]:SendMessage("Command", {
		Kind = "Destroy",
		ID = ID,
	})

	TrackByID[ID] = nil
	WorkerLoads[trackRecord.WorkerIndex] = math.max(0, WorkerLoads[trackRecord.WorkerIndex] - 1)

	return true
end

return module
