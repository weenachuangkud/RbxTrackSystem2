--!optimize 2
--!native

local RunService = game:GetService("RunService")

local Utils = require(script.Parent.Utils)
local GetTotalLength = Utils.GetTotalLength
local LerpThroughPoints = Utils.LerpThroughPoints

local module = {}

local Connection: RBXScriptConnection? = nil
local TracksFolder: Folder? = nil
local Context: SharedTable? = nil

local TrackByID = {}
local ActiveTracks = {}

local LOD_LENGTH = 1
local EPSILON = 1e-6

local function GetTrackRoot(trackInstance: Instance): BasePart
	if trackInstance:IsA("BasePart") then
		return trackInstance
	end

	local main = trackInstance:FindFirstChild("Main", true)
	assert(main and main:IsA("BasePart"), "Track models must contain a BasePart named 'Main'")

	return main
end

local function GetVisualParts(trackInstance: Instance): { BasePart }
	local parts = {}

	if trackInstance:IsA("BasePart") then
		table.insert(parts, trackInstance)
		return parts
	end

	for _, descendant in trackInstance:GetDescendants() do
		if descendant:IsA("BasePart") then
			table.insert(parts, descendant)
		end
	end

	return parts
end

local function SetPartsTransparency(parts: { BasePart }, transparency: number)
	for _, part in parts do
		part.Transparency = transparency
	end
end

local function CreateTread(trackData, segment: number)
	local settings = trackData.TrackSettings
	local trackInstance = settings.TrackModel:Clone()

	trackInstance.Name = "trackpart_" .. tostring(segment)
	trackInstance.Parent = trackData.TrackFolder

	local detailedVisible = trackData.IsActive and not trackData.Variables.LodActivated
	local tread = {
		Instance = trackInstance,
		Root = GetTrackRoot(trackInstance),
		VisualParts = GetVisualParts(trackInstance),

		MiddleInstance = nil,
		MiddleRoot = nil,
		MiddleVisualParts = nil,
	}

	SetPartsTransparency(tread.VisualParts, if detailedVisible then 0 else 1)

	if settings.MiddleTrack then
		local middleInstance = settings.MiddleTrack:Clone()
		middleInstance.Name = "middletrack_" .. tostring(segment)
		middleInstance.Parent = trackData.TrackFolder

		tread.MiddleInstance = middleInstance
		tread.MiddleRoot = GetTrackRoot(middleInstance)
		tread.MiddleVisualParts = GetVisualParts(middleInstance)

		SetPartsTransparency(tread.MiddleVisualParts, if detailedVisible then 0 else 1)
	end

	return tread
end

local function DestroyTread(tread)
	if tread.MiddleInstance then
		tread.MiddleInstance:Destroy()
	end

	tread.Instance:Destroy()
end

local function PublishParts(trackData)
	local output = trackData.Output
	output.TreadCount = #trackData.Variables.Treads
	output.HasMiddle = trackData.TrackSettings.MiddleTrack ~= nil
	output.PartsVersion += 1
end

local function ResizeTreads(trackData, requiredCount: number)
	local treads = trackData.Variables.Treads

	while #treads < requiredCount do
		table.insert(treads, CreateTread(trackData, #treads + 1))
	end

	while #treads > requiredCount do
		local tread = treads[#treads]
		DestroyTread(tread)
		treads[#treads] = nil
	end

	PublishParts(trackData)
end

local function ApplyVisibility(trackData)
	local variables = trackData.Variables
	local active = trackData.IsActive
	local showDetailed = active and not variables.LodActivated
	local showLOD = active and variables.LodActivated

	for _, tread in variables.Treads do
		SetPartsTransparency(tread.VisualParts, if showDetailed then 0 else 1)

		if tread.MiddleVisualParts then
			SetPartsTransparency(tread.MiddleVisualParts, if showDetailed then 0 else 1)
		end
	end

	SetPartsTransparency(variables.LODParts, if showLOD then 0 else 1)

	if not active or variables.LodActivated then
		trackData.Output.Count = 0
	end
end

local function RemoveActiveTrack(trackData)
	local index = trackData._ActiveIndex
	if not index then
		return
	end

	local lastIndex = #ActiveTracks
	local lastTrack = ActiveTracks[lastIndex]

	if index ~= lastIndex then
		ActiveTracks[index] = lastTrack
		lastTrack._ActiveIndex = index
	end

	ActiveTracks[lastIndex] = nil
	trackData._ActiveIndex = nil
end

local function SetActive(trackData, enabled: boolean)
	local isRegistered = trackData._ActiveIndex ~= nil
	trackData.IsActive = enabled

	if isRegistered == enabled then
		return
	end

	if enabled then
		local index = #ActiveTracks + 1
		ActiveTracks[index] = trackData
		trackData._ActiveIndex = index
	else
		RemoveActiveTrack(trackData)
	end

	ApplyVisibility(trackData)
end

local function CreateLODPart(trackData, targetCFrame: CFrame, length: number)
	if length <= EPSILON then
		return
	end

	local settings = trackData.TrackSettings
	local mainPart = trackData.Variables.MainPart

	local lodPart = Utils.CreatePart()
	lodPart.Name = "lodtrack_" .. tostring(#trackData.Variables.LODParts + 1)
	lodPart.CFrame = targetCFrame
	lodPart.Size = Vector3.new(
		settings.LowDetailPartHeight or 1,
		settings.LowDetailPartWidth or 1,
		length
	)
	lodPart.Parent = trackData.TrackFolder

	Utils.WeldConstraint(lodPart, mainPart)
	table.insert(trackData.Variables.LODParts, lodPart)
end

local function BuildLODParts(trackData, points)
	for index = 1, #points - 1 do
		local currentPoint = points[index]
		local nextPoint = points[index + 1]

		if #currentPoint > 2 then
			local p1: vector = currentPoint[1]
			local p2: vector = currentPoint[2]
			local wheel: BasePart = currentPoint[3]
			local radius = wheel.Size.Z / 2
			local center = Utils.Vector3ToVector(wheel.Position)
			local lookVector = Utils.Vector3ToVector(wheel.CFrame.RightVector)

			local v1 = vector.normalize(p1 - center)
			local v2 = vector.normalize(p2 - center)
			local angle = math.acos(math.clamp(vector.dot(v1, v2), -1, 1))
			local arcLength = angle * radius
			local segmentCount = math.ceil(arcLength / LOD_LENGTH)

			for segment = 1, segmentCount do
				local t1 = (segment - 1) / segmentCount
				local t2 = segment / segmentCount

				local pos1 = Utils.CreateCircularArc(center, p1, p2, radius, lookVector, t1)
				local pos2 = Utils.CreateCircularArc(center, p1, p2, radius, lookVector, t2)

				local midpoint = (pos1 + pos2) / 2
				local targetCFrame = CFrame.lookAt(
					Utils.VectorToVector3(midpoint),
					Utils.VectorToVector3(pos2),
					wheel.CFrame.RightVector
				)

				CreateLODPart(trackData, targetCFrame, vector.magnitude(pos2 - pos1))
			end

			local lineEnd: vector = nextPoint[1]
			local lineLength = vector.magnitude(p2 - lineEnd)

			if lineLength > EPSILON then
				local midpoint = (p2 + lineEnd) / 2
				local targetCFrame = CFrame.lookAt(
					Utils.VectorToVector3(midpoint),
					Utils.VectorToVector3(lineEnd),
					wheel.CFrame.RightVector
				)

				CreateLODPart(trackData, targetCFrame, lineLength)
			end
		else
			local p1: vector = currentPoint[1]
			local wheel: BasePart = currentPoint[2]
			local p2: vector = nextPoint[1]
			local lineLength = vector.magnitude(p1 - p2)

			if lineLength > EPSILON then
				local midpoint = (p1 + p2) / 2
				local targetCFrame = CFrame.lookAt(
					Utils.VectorToVector3(midpoint),
					Utils.VectorToVector3(p2),
					wheel.CFrame.RightVector
				)

				CreateLODPart(trackData, targetCFrame, lineLength)
			end
		end
	end
end

local function GetWheelData(wheelParts: { Instance }): (BasePart, { BasePart }, { boolean })
	local wheelSlots = {}
	local mainPart = nil
	local maxIndex = 0

	for _, wheel in wheelParts do
		if not wheel:IsA("BasePart") then
			continue
		end

		if wheel.Name == "Main" then
			mainPart = wheel
			continue
		end

		local index = tonumber(wheel.Name:split("_")[1])
		assert(index and index >= 1, "Wheel names must start with a positive index, for example '1_Idler'")
		assert(not wheelSlots[index], "Duplicate wheel index: " .. tostring(index))

		wheelSlots[index] = wheel
		maxIndex = math.max(maxIndex, index)
	end

	assert(mainPart, "Missing 'Main' BasePart")
	assert(maxIndex >= 2, "At least two indexed wheel parts are required")

	local wheels = table.create(maxIndex)
	local wheelTypes = table.create(maxIndex)

	for index = 1, maxIndex do
		local wheel = wheelSlots[index]
		assert(wheel, "Missing wheel index: " .. tostring(index))

		wheels[index] = wheel
		wheelTypes[index] = wheel.Name:split("_")[2] ~= nil
	end

	return mainPart, wheels, wheelTypes
end

local function InitializeTrackData(trackData, wheelParts: { Instance })
	local settings = trackData.TrackSettings
	assert(settings.TrackModel, "TrackSettings.TrackModel is required")
	assert(settings.TrackLength and settings.TrackLength > 0, "TrackSettings.TrackLength must be greater than zero")

	local mainPart, wheels, wheelTypes = GetWheelData(wheelParts)

	local variables = trackData.Variables
	variables.MainPart = mainPart
	variables.Wheels = wheels
	variables.WheelTypes = wheelTypes

	local trackFolder = Instance.new("Folder")
	trackFolder.Name = tostring(trackData.ID)
	trackFolder.Parent = TracksFolder
	trackData.TrackFolder = trackFolder

	local points = Utils.ReturnPoints(wheels, wheelTypes)
	local _, totalLength = GetTotalLength(points)

	assert(totalLength > EPSILON, "Calculated track path length must be greater than zero")

	local numberOfParts = math.max(1, math.ceil(totalLength / settings.TrackLength))
	ResizeTreads(trackData, numberOfParts)
	BuildLODParts(trackData, points)
	ApplyVisibility(trackData)

	trackData.Output.Initialized = true
end

local function BeginOutput(output): number
	local version = math.abs(output.Version or 0) + 1
	output.Version = -version
	return version
end

local function FinishOutput(output, version: number, count: number)
	local previousCount = output.Count or 0

	for index = count + 1, previousCount do
		output[index] = nil
	end

	output.Count = count
	output.Version = version
end

local function UpdateTrack(trackData, deltaTime: number, cameraPosition: Vector3?, lowQuality: boolean, visibilityChanges, resizeChanges)
	local output = trackData.Output
	local version = BeginOutput(output)
	local variables = trackData.Variables
	local mainPart = variables.MainPart

	if not mainPart or not mainPart.Parent then
		FinishOutput(output, version, 0)
		return
	end

	local useLOD = trackData.ForceLOD or lowQuality

	if not useLOD and cameraPosition then
		local difference = cameraPosition - mainPart.Position
		useLOD = difference:Dot(difference) > trackData.LODDistance * trackData.LODDistance
	end

	if useLOD ~= variables.LodActivated then
		variables.LodActivated = useLOD
		table.insert(visibilityChanges, trackData)
	end

	if useLOD then
		FinishOutput(output, version, 0)
		return
	end

	local points = Utils.ReturnPoints(variables.Wheels, variables.WheelTypes)
	local lengthTable, totalLength = GetTotalLength(points)

	if totalLength <= EPSILON then
		FinishOutput(output, version, 0)
		return
	end

	local settings = trackData.TrackSettings
	local numberOfParts = math.max(1, math.ceil(totalLength / settings.TrackLength))
	local treadCount = #variables.Treads

	if treadCount ~= numberOfParts then
		table.insert(resizeChanges, {
			TrackData = trackData,
			RequiredCount = numberOfParts,
		})
	end

	variables.Offset = (variables.Offset + (trackData.Speed * deltaTime) / totalLength) % 1

	local moveCount = 0
	local processCount = math.min(treadCount, numberOfParts)

	for segment = 1, processCount do
		local tread = variables.Treads[segment]
		local t1 = (((segment - 1) / numberOfParts) + variables.Offset) % 1
		local t2 = ((segment / numberOfParts) + variables.Offset) % 1

		local pos1, face = LerpThroughPoints(t1, lengthTable, totalLength)
		local pos2 = LerpThroughPoints(t2, lengthTable, totalLength)

		local midpoint = (pos1 + pos2) / 2
		local targetCFrame = CFrame.lookAt(midpoint, pos2, face)

		moveCount += 1
		output[moveCount] = targetCFrame

		if tread.MiddleRoot then
			local t3 = ((segment + 1) / numberOfParts + variables.Offset) % 1
			local pos3, face3 = LerpThroughPoints(t3, lengthTable, totalLength)

			local midpoint2 = (pos2 + pos3) / 2
			local middlePoint = (midpoint + midpoint2) / 2
			local middleCFrame = CFrame.lookAt(middlePoint, pos3, face3)

			moveCount += 1
			output[moveCount] = middleCFrame
		end
	end

	FinishOutput(output, version, moveCount)
end

local function UpdateTracks(deltaTime: number)
	local context = Context
	local cameraPosition = if context.HasCamera then context.CameraPosition else nil
	local lowQuality = context.LowQuality

	local visibilityChanges = {}
	local resizeChanges = {}

	for _, trackData in ActiveTracks do
		local success, result = pcall(
			UpdateTrack,
			trackData,
			deltaTime,
			cameraPosition,
			lowQuality,
			visibilityChanges,
			resizeChanges
		)

		if not success then
			trackData.Output.Error = tostring(result)
			trackData.Output.Version = math.abs(trackData.Output.Version or 0)
			trackData.Output.Count = 0
		end
	end

	if #visibilityChanges == 0 and #resizeChanges == 0 then
		return
	end

	task.synchronize()

	for _, trackData in visibilityChanges do
		ApplyVisibility(trackData)
	end

	for _, resizeData in resizeChanges do
		local trackData = resizeData.TrackData
		if TrackByID[trackData.ID] == trackData then
			ResizeTreads(trackData, resizeData.RequiredCount)
		end
	end
end

function module.Init(context: SharedTable, tracksFolder: Folder)
	if Connection then
		return
	end

	Context = context
	TracksFolder = tracksFolder
	Connection = RunService.RenderStepped:ConnectParallel(UpdateTracks)
end

function module.AddTrack(ID: number, trackSettings, wheelParts: { Instance }, output: SharedTable)
	assert(Connection, "Worker simulation is not initialized")
	assert(not TrackByID[ID], "Track ID is already registered")

	local trackData = {
		ID = ID,
		IsActive = false,
		Speed = 0,
		LODDistance = 100,
		ForceLOD = false,

		TrackSettings = trackSettings,
		TrackFolder = nil,
		Output = output,

		Variables = {
			Offset = 0,
			Wheels = {},
			WheelTypes = {},
			Treads = {},
			LODParts = {},
			MainPart = nil,
			LodActivated = false,
		},

		_ActiveIndex = nil,
	}

	local success, result = pcall(InitializeTrackData, trackData, wheelParts)
	if not success then
		if trackData.TrackFolder then
			trackData.TrackFolder:Destroy()
		end
		error(result, 2)
	end

	TrackByID[ID] = trackData
	return trackData
end

function module.UpdateData(data)
	assert(type(data) == "table", "UpdateData expects a table containing ID")
	assert(type(data.ID) == "number", "UpdateData requires a numeric ID")

	local trackData = TrackByID[data.ID]
	if not trackData then
		return false
	end

	if data.Speed ~= nil then
		assert(type(data.Speed) == "number", "Speed must be a number")
		trackData.Speed = data.Speed
	end

	if data.LODDistance ~= nil then
		assert(type(data.LODDistance) == "number", "LODDistance must be a number")
		trackData.LODDistance = data.LODDistance
	end

	if data.ForceLOD ~= nil then
		assert(type(data.ForceLOD) == "boolean", "ForceLOD must be a boolean")
		trackData.ForceLOD = data.ForceLOD
		if data.ForceLOD then
			trackData.Variables.LodActivated = true
		end
		ApplyVisibility(trackData)
	end

	if data.IsActive ~= nil then
		assert(type(data.IsActive) == "boolean", "IsActive must be a boolean")
		SetActive(trackData, data.IsActive)
	end

	return true
end

function module.Destroy(ID: number): boolean
	local trackData = TrackByID[ID]
	if not trackData then
		return false
	end

	RemoveActiveTrack(trackData)
	TrackByID[ID] = nil

	if trackData.TrackFolder then
		trackData.TrackFolder:Destroy()
		trackData.TrackFolder = nil
	end

	trackData.Output.Destroyed = true
	trackData.Output.Count = 0
	trackData.Output.Version = math.abs(trackData.Output.Version or 0) + 1

	table.clear(trackData.Variables.Treads)
	table.clear(trackData.Variables.LODParts)
	table.clear(trackData.Variables.Wheels)
	table.clear(trackData.Variables.WheelTypes)

	trackData.Variables.MainPart = nil
	trackData.IsActive = false
	trackData._ActiveIndex = nil

	return true
end

return module
