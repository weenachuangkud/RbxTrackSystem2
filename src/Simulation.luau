--!optimize 2
--!native

local RunService = game:GetService("RunService")

local Utils = require(script.Parent.Utils)
local TypeDef = require(script.Parent.TypeDefinitions)

local GetTotalLength = Utils.GetTotalLength
local LerpThroughPoints = Utils.LerpThroughPoints

local module = {}

local Connection: RBXScriptConnection? = nil
local TracksFolder: Folder? = nil

local NextID = 0
local TrackByID: { [number]: TypeDef.TrackData } = {}
local ActiveTracks: { TypeDef.TrackData } = {}

local MoveParts: { BasePart } = {}
local MoveCFrames: { CFrame } = {}
local MoveCount = 0
local PreviousMoveCount = 0

local LOD_LENGTH = 1
local EPSILON = 1e-6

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
		parts[1] = trackInstance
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

local function CreateTread(trackData: TypeDef.TrackData, segment: number): TypeDef.TrackTreadData
	local settings = trackData.TrackSettings
	local trackInstance = settings.TrackModel:Clone()

	trackInstance.Name = "trackpart_" .. tostring(segment)
	trackInstance.Parent = trackData.TrackFolder

	local tread = {
		Instance = trackInstance,
		Root = GetTrackRoot(trackInstance),
		VisualParts = GetVisualParts(trackInstance),
		Motor = nil,

		MiddleInstance = nil,
		MiddleRoot = nil,
		MiddleVisualParts = nil,
		MiddleMotor = nil,
	}

	local detailedVisible = trackData.IsActive and not trackData.Variables.LodActivated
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

local function DestroyTread(tread: TypeDef.TrackTreadData)
	if tread.Motor then
		tread.Motor:Destroy()
		tread.Motor = nil
	end

	if tread.MiddleMotor then
		tread.MiddleMotor:Destroy()
		tread.MiddleMotor = nil
	end

	if tread.MiddleInstance then
		tread.MiddleInstance:Destroy()
	end

	if tread.Instance then
		tread.Instance:Destroy()
	end
end

local function ResizeTreads(trackData: TypeDef.TrackData, requiredCount: number)
	local treads = trackData.Variables.Treads

	while #treads < requiredCount do
		local segment = #treads + 1
		treads[segment] = CreateTread(trackData, segment)
	end

	while #treads > requiredCount do
		local tread = treads[#treads]
		DestroyTread(tread)
		treads[#treads] = nil
	end
end

local function ApplyVisibility(trackData: TypeDef.TrackData)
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
end

local function RemoveActiveTrack(trackData: TypeDef.TrackData)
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

local function SetActive(trackData: TypeDef.TrackData, enabled: boolean)
	local isRegistered = trackData._ActiveIndex ~= nil
	if isRegistered == enabled then
		trackData.IsActive = enabled
		if not enabled then
			Utils.ClearGroundCheckDebug(trackData.ID)
		end
		return
	end

	trackData.IsActive = enabled

	if not enabled then
		Utils.ClearGroundCheckDebug(trackData.ID)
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

local function AppendMove(part: BasePart, targetCFrame: CFrame)
	if not part.Parent then
		return
	end

	MoveCount += 1
	MoveParts[MoveCount] = part
	MoveCFrames[MoveCount] = targetCFrame
end

local function UpdateTreadMotor(
	mainPart: BasePart,
	root: BasePart,
	visualParts: { BasePart },
	motor: Motor6D?,
	targetCFrame: CFrame
): Motor6D
	if not motor then
		for _, part in visualParts do
			part.Anchored = false
			part.Massless = true
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
		end

		root.CFrame = targetCFrame

		motor = Instance.new("Motor6D")
		motor.Name = "TreadMotor"
		motor.Part0 = mainPart
		motor.Part1 = root
		motor.C0 = mainPart.CFrame:ToObjectSpace(targetCFrame)
		motor.C1 = CFrame.identity
		motor.Parent = mainPart
	elseif motor.Part0 ~= mainPart or motor.Part1 ~= root then
		error("Tread Motor6D is no longer connected to its chassis or tread root")
	elseif motor.Parent ~= mainPart then
		motor.Parent = mainPart
	end

	return motor
end

local function CreateLODPart(
	trackData: TypeDef.TrackData,
	targetCFrame: CFrame,
	length: number,
	groundOffset: number,
	groundY: number?,
	partIndex: number
)
	if length <= EPSILON then
		return
	end

	local settings = trackData.TrackSettings
	local lodParts = trackData.Variables.LODParts
	local lodPart = lodParts[partIndex]

	if not lodPart then
		lodPart = Utils.CreatePart()
		lodPart.Anchored = true
		lodPart.Parent = trackData.TrackFolder
		lodParts[partIndex] = lodPart
	end

	lodPart.Name = "lodtrack_" .. tostring(partIndex)
	lodPart.Size = Vector3.new(
		settings.LowDetailPartHeight or 1,
		settings.LowDetailPartWidth or 1,
		length
	)

	local correction = Utils.GetGroundCorrection(
		targetCFrame.Position,
		targetCFrame,
		lodPart.Size,
		groundOffset,
		groundY
	)
	lodPart.CFrame = targetCFrame + Vector3.new(0, correction, 0)
end

local function BuildLODParts(
	trackData: TypeDef.TrackData,
	points,
	groundOffset: number,
	groundY: number?
)
	local partIndex = 0
	local function AddLODPart(targetCFrame: CFrame, length: number)
		if length <= EPSILON then
			return
		end

		partIndex += 1
		CreateLODPart(trackData, targetCFrame, length, groundOffset, groundY, partIndex)
	end

	for index = 1, #points - 1 do
		local currentPoint = points[index]
		local nextPoint = points[index + 1]

		if #currentPoint > 2 then
			local p1: vector = currentPoint[1]
			local p2: vector = currentPoint[2]
			local wheel: BasePart = currentPoint[3]
			local radius = wheel.Size.Z / 2 + (trackData.TrackSettings.TrackOffset or 0)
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

				AddLODPart(targetCFrame, vector.magnitude(pos2 - pos1))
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

				AddLODPart(targetCFrame, lineLength)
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

				AddLODPart(targetCFrame, lineLength)
			end
		end
	end

	local lodParts = trackData.Variables.LODParts
	for index = #lodParts, partIndex + 1, -1 do
		lodParts[index]:Destroy()
		lodParts[index] = nil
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
		wheelTypes[index] = wheels[index].Name:split("_")[2] ~= nil
	end

	return mainPart, wheels, wheelTypes
end

local function InitializeTrackData(trackData: TypeDef.TrackData, wheelParts: { Instance })
	local settings = trackData.TrackSettings
	assert(settings.TrackModel, "TrackSettings.TrackModel is required")
	assert(settings.TrackLength and settings.TrackLength > 0, "TrackSettings.TrackLength must be greater than zero")
	assert(
		settings.TreadMode == nil or settings.TreadMode == "BulkMoveTo" or settings.TreadMode == "Motor6D",
		"TrackSettings.TreadMode must be 'BulkMoveTo' or 'Motor6D'"
	)

	local mainPart, wheels, wheelTypes = GetWheelData(wheelParts)

	local variables = trackData.Variables
	variables.MainPart = mainPart
	variables.Wheels = wheels
	variables.WheelTypes = wheelTypes

	local trackFolder = Instance.new("Folder")
	trackFolder.Name = tostring(trackData.ID)
	trackFolder.Parent = GetTracksFolder()
	trackData.TrackFolder = trackFolder

	local trackOffset = settings.TrackOffset or 0
	if settings.GroundCheck then
		local raycastParams = RaycastParams.new()
		raycastParams.FilterType = Enum.RaycastFilterType.Exclude
		raycastParams.FilterDescendantsInstances = { mainPart.Parent, trackFolder }
		variables.GroundCheckParams = raycastParams
	end

	local points = Utils.ReturnPoints(wheels, wheelTypes, trackOffset)
	local groundOffset = settings.GroundOffset or 0
	local _, totalLength = GetTotalLength(points, trackOffset)

	assert(totalLength > EPSILON, "Calculated track path length must be greater than zero")

	local numberOfParts = math.max(1, math.ceil(totalLength / settings.TrackLength))
	ResizeTreads(trackData, numberOfParts)
	local groundY = if settings.GroundCheck and variables.GroundCheckParams
		then Utils.GetGroundY(wheels, variables.GroundCheckParams, settings.GroundCheckDistance, settings.GroundCheckHeight)
		else nil
	BuildLODParts(trackData, points, if settings.GroundCheck then groundOffset else 0, groundY)
end

local function UpdateTrack(trackData: TypeDef.TrackData, deltaTime: number, cameraPosition: Vector3?, lowQuality: boolean)
	local variables = trackData.Variables
	local mainPart = variables.MainPart

	if not mainPart or not mainPart.Parent then
		return
	end

	local useLOD = trackData.ForceLOD or lowQuality

	if not useLOD and cameraPosition then
		local difference = cameraPosition - mainPart.Position
		useLOD = difference:Dot(difference) > trackData.LODDistance * trackData.LODDistance
	end

	if useLOD ~= variables.LodActivated then
		variables.LodActivated = useLOD
		ApplyVisibility(trackData)
	end

	if useLOD then
		local settings = trackData.TrackSettings
		local trackOffset = settings.TrackOffset or 0
		local points = Utils.ReturnPoints(variables.Wheels, variables.WheelTypes, trackOffset)
		local groundY = if settings.GroundCheck and variables.GroundCheckParams
			then Utils.GetGroundY(
				variables.Wheels,
				variables.GroundCheckParams,
				settings.GroundCheckDistance,
				settings.GroundCheckHeight
			)
			else nil

		BuildLODParts(
			trackData,
			points,
			if settings.GroundCheck then settings.GroundOffset or 0 else 0,
			groundY
		)

		Utils.ClearGroundCheckDebug(trackData.ID)
		return
	end

	local trackOffset = trackData.TrackSettings.TrackOffset or 0
	local points = Utils.ReturnPoints(variables.Wheels, variables.WheelTypes, trackOffset)
	local groundCheckParams = if trackData.TrackSettings.GroundCheck then variables.GroundCheckParams else nil
	local groundOffset = trackData.TrackSettings.GroundOffset or 0
	local groundY = nil
	if groundCheckParams then
		local origin, direction, result = Utils.GetGroundCheck(variables.Wheels, groundCheckParams, trackData.TrackSettings.GroundCheckDistance, trackData.TrackSettings.GroundCheckHeight)
		groundY = if result then result.Position.Y else nil

		if trackData.TrackSettings.GroundCheckDebug and origin and direction then
			Utils.UpdateGroundCheckDebug(trackData.ID, origin, direction, if result then result.Position else nil)
		else
			Utils.ClearGroundCheckDebug(trackData.ID)
		end
	else
		Utils.ClearGroundCheckDebug(trackData.ID)
	end
	local lengthTable, totalLength = GetTotalLength(points, trackOffset)

	if totalLength <= EPSILON then
		return
	end

	local settings = trackData.TrackSettings
	local numberOfParts = math.max(1, math.ceil(totalLength / settings.TrackLength))

	ResizeTreads(trackData, numberOfParts)

	variables.Offset = (variables.Offset + (trackData.Speed * deltaTime) / totalLength) % 1

	for segment, tread in variables.Treads do
		local t1 = (((segment - 1) / numberOfParts) + variables.Offset) % 1
		local t2 = ((segment / numberOfParts) + variables.Offset) % 1

		local pos1, face = LerpThroughPoints(t1, lengthTable, totalLength, trackOffset)
		local pos2 = LerpThroughPoints(t2, lengthTable, totalLength, trackOffset)

		local midpoint = (pos1 + pos2) / 2
		local targetCFrame = CFrame.lookAt(midpoint, pos2, face)

		if groundCheckParams then
			local correction = Utils.GetGroundCorrection(
				midpoint,
				targetCFrame,
				tread.Root.Size,
				groundOffset,
				groundY
			)
			targetCFrame += Vector3.new(0, correction, 0)
		end

		if settings.TreadMode == "Motor6D" then
			if tread.Motor then
				if trackData.Speed ~= 0 then
					tread.Motor.Transform = tread.Motor.C0:Inverse()
						* mainPart.CFrame:ToObjectSpace(targetCFrame)
				end
			else
				tread.Motor = UpdateTreadMotor(mainPart, tread.Root, tread.VisualParts, nil, targetCFrame)
			end
		else
			AppendMove(tread.Root, targetCFrame)
		end

		if tread.MiddleRoot and tread.MiddleVisualParts then
			local t3 = ((segment + 1) / numberOfParts + variables.Offset) % 1
			local pos3, face3 = LerpThroughPoints(t3, lengthTable, totalLength, trackOffset)

			local midpoint2 = (pos2 + pos3) / 2
			local middlePoint = (midpoint + midpoint2) / 2
			local middleCFrame = CFrame.lookAt(middlePoint, pos3, face3)

			if groundCheckParams then
				local correction = Utils.GetGroundCorrection(
					middlePoint,
					middleCFrame,
					tread.MiddleRoot.Size,
					groundOffset,
					groundY
				)
				middleCFrame += Vector3.new(0, correction, 0)
			end

			if settings.TreadMode == "Motor6D" then
				if tread.MiddleMotor then
					if trackData.Speed ~= 0 then
						tread.MiddleMotor.Transform = tread.MiddleMotor.C0:Inverse()
							* mainPart.CFrame:ToObjectSpace(middleCFrame)
					end
				else
					tread.MiddleMotor = UpdateTreadMotor(
						mainPart,
						tread.MiddleRoot,
						tread.MiddleVisualParts,
						nil,
						middleCFrame
					)
				end
			else
				AppendMove(tread.MiddleRoot, middleCFrame)
			end
		end
	end
end

local function UpdateTracks(deltaTime: number)
	MoveCount = 0

	local camera = workspace.CurrentCamera
	local cameraPosition = if camera then camera.CFrame.Position else nil
	local lowQuality = UserSettings().GameSettings.SavedQualityLevel == Enum.SavedQualitySetting.QualityLevel1

	for _, trackData in ActiveTracks do
		UpdateTrack(trackData, deltaTime, cameraPosition, lowQuality)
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

function module.Init()
	if Connection then
		return
	end

	assert(RunService:IsClient(), "TrackRenderer is a client-side renderer")

	GetTracksFolder()
	Connection = RunService.RenderStepped:Connect(UpdateTracks)
end

function module.AddTrack(trackSettings: TypeDef.TrackSettings, wheelParts: { Instance }): TypeDef.TrackData
	assert(Connection, "Call TrackRenderer.Init() before creating tracks")

	NextID += 1

	local trackData: TypeDef.TrackData = {
		ID = NextID,

		IsActive = false,
		Speed = 0,
		LODDistance = 100,
		ForceLOD = false,

		TrackSettings = trackSettings,
		TrackFolder = nil,

		Variables = {
			Offset = 0,
			Wheels = {},
			WheelTypes = {},
			Treads = {},
			LODParts = {},
			MainPart = nil,
			GroundCheckParams = nil,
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

	TrackByID[trackData.ID] = trackData
	return trackData
end

function module.UpdateData(data: TypeDef.TrackUpdateData): boolean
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

	if data.GroundCheckDistance ~= nil then
		assert(type(data.GroundCheckDistance) == "number" and data.GroundCheckDistance >= 0, "GroundCheckDistance must be a non-negative number")
		trackData.TrackSettings.GroundCheckDistance = data.GroundCheckDistance
	end

	if data.GroundCheckHeight ~= nil then
		assert(type(data.GroundCheckHeight) == "number", "GroundCheckHeight must be a number")
		trackData.TrackSettings.GroundCheckHeight = data.GroundCheckHeight
	end

	if data.ForceLOD ~= nil then
		assert(type(data.ForceLOD) == "boolean", "ForceLOD must be a boolean")
		trackData.ForceLOD = data.ForceLOD

		if data.ForceLOD then
			trackData.Variables.LodActivated = true
			ApplyVisibility(trackData)
		end
	end

	if data.IsActive ~= nil then
		assert(type(data.IsActive) == "boolean", "IsActive must be a boolean")
		SetActive(trackData, data.IsActive)
	end

	return true
end

function module.Destroy(trackDataOrID: TypeDef.TrackHandle | number): boolean
	local ID: number = if type(trackDataOrID) == "table" then trackDataOrID.ID else trackDataOrID

	local trackData = TrackByID[ID]
	if not trackData then
		return false
	end

	RemoveActiveTrack(trackData)
	Utils.ClearGroundCheckDebug(ID)
	TrackByID[ID] = nil

	for _, tread in trackData.Variables.Treads do
		DestroyTread(tread)
	end

	if trackData.TrackFolder then
		trackData.TrackFolder:Destroy()
		trackData.TrackFolder = nil
	end

	table.clear(trackData.Variables.Treads)
	table.clear(trackData.Variables.LODParts)
	table.clear(trackData.Variables.Wheels)
	table.clear(trackData.Variables.WheelTypes)

	trackData.Variables.MainPart = nil
	trackData.IsActive = false
	trackData._ActiveIndex = nil

	return true
end

function module.Deinit()
	if Connection then
		Connection:Disconnect()
		Connection = nil
	end

	local IDs = {}
	for ID in TrackByID do
		table.insert(IDs, ID)
	end

	for _, ID in IDs do
		module.Destroy(ID)
	end

	NextID = 0
	TracksFolder = nil
	table.clear(MoveParts)
	table.clear(MoveCFrames)
	MoveCount = 0
	PreviousMoveCount = 0
end

return module

