--[[
	- Author: Mawin CK
	- Date: 2026
]]

--!optimize 2
--!native

-- Services
local RS = game:GetService("RunService")

-- Variables
local Connection: RBXScriptConnection? = nil
local TrackObjects: {[number]: any} = {}

local Camera = workspace.CurrentCamera

-- Folder
local TracksFolder = workspace.Terrain:FindFirstChild("Tracks")
if not TracksFolder then
	TracksFolder = Instance.new("Folder")
	TracksFolder.Parent = workspace.Terrain
	TracksFolder.Name = "Tracks"
end

-- Requires
local Utils = require(script.Parent.Utils)
local TypeDef = require(script.Parent.TypeDefinitions)

-- Local functions
function InitTrackObject(TrackObject: TypeDef.TrackSettings, WheelParts: {BasePart})
	local TrackFolder = TracksFolder:FindFirstChild(tostring(TrackObject.ID))
	if not TrackFolder then
		TrackFolder = Instance.new("Folder")
		TrackFolder.Name = TrackObject.ID
		TrackFolder.Parent = TracksFolder
	end

	for _, wheel in WheelParts do
		if wheel:IsA("BasePart") then
			if wheel.Name == "Main" then
				TrackObject.Variables.MainPart = wheel
				continue
			end
			local Names = wheel.Name:split("_")
			local currentindex: number = tonumber(Names[1]) or error("nil")
			TrackObject.Variables.Wheels[currentindex] = wheel
		end
	end

	if TrackObject.Variables.MainPart == nil then
		error("missing: Main: BasePart")
	end

	local Points = Utils.ReturnPoints(TrackObject.Variables.Wheels)
	local _, TotalLength = Utils.GetTotalLength(Points)
	local NumberOfParts = math.ceil(TotalLength / TrackObject.TrackSettings.TrackLength)

	for segment = 1, NumberOfParts do
		local TrackPart = TrackObject.TrackSettings.TrackModel
		TrackPart = TrackPart:Clone() :: Model
		TrackPart.Parent = TrackFolder
		TrackPart.Name = "trackpart_" .. tostring(segment)

		for _, v in TrackPart:GetDescendants() do
			if v:IsA("BasePart") then
				v.Transparency = 1
			end
		end

		TrackObject.variables.Treads[segment] = {
			trackpart = TrackPart,
		}

		if TrackObject.track_settings.MiddleTrack then
			local MiddleTrack = TrackObject.track_settings.MiddleTrack:Clone()
			MiddleTrack.Parent = TrackFolder
			MiddleTrack.Name = "middletrack_" .. tostring(segment)
			TrackObject.variables.MiddleTracks[TrackPart] = MiddleTrack
			for _, v in MiddleTrack:GetDescendants() do
				if v:IsA("BasePart") then
					v.Transparency = 1
				end
			end
		end
	end

	local lodlengthcurve = 1
	--generate LOD parts
	for i = 1, #Points - 1 do
		local currentPoint = Points[i]
		local nextpoint = Points[i + 1]

		if #currentPoint > 2 then
			local p1: vector = currentPoint[1] :: vector
			local p2: vector = currentPoint[2] :: vector
			local wheel: BasePart = currentPoint[3] :: BasePart
			local radius = wheel.Size.Z / 2
			local v1 = vector.normalize(p1 - Utils.Vector3ToVector(wheel.Position))
			local v2 = vector.normalize(p2 - Utils.Vector3ToVector(wheel.Position))
			local angle = math.acos(vector.dot(v1, v2))
			local arcLength = angle * radius
			local numberofpartscurve = math.ceil(arcLength / lodlengthcurve)
			for segment = 1, numberofpartscurve do
				local t1 = (segment - 1) / numberofpartscurve
				local t2 = segment / numberofpartscurve
				local pos1 = Utils.CreateCircularArc(
					Utils.Vector3ToVector(wheel.Position),
					p1,
					p2,
					radius,
					Utils.Vector3ToVector(wheel.CFrame.RightVector),
					t1
				)
				local pos2 = Utils.CreateCircularArc(
					Utils.Vector3ToVector(wheel.Position),
					p1,
					p2,
					radius,
					Utils.Vector3ToVector(wheel.CFrame.RightVector),
					t2
				)

				local midpoint = (pos1 + pos2) / 2
				local targetcf = CFrame.lookAt(
					Utils.VectorToVector3(midpoint),
					Utils.VectorToVector3(pos2),
					wheel.CFrame.RightVector
				)
				local LODPart = Utils.createpart() :: BasePart
				LODPart.Parent = workspace.Terrain
				LODPart.CFrame = targetcf
				LODPart.Size = Vector3.new(
					TrackObject.track_settings.LowDetailPartHeight :: number,
					TrackObject.track_settings.LowDetailPartWidth :: number,
					lodlengthcurve
				)
				Utils.weldconstaint(LODPart, TrackObject.variables.MainPart :: BasePart)
				table.insert(TrackObject.variables.LODParts, LODPart)
			end

			local pos2 = nextpoint[1] :: vector
			local midpoint = (p2 + pos2) / 2
			local targetcf =
				CFrame.lookAt(Utils.VectorToVector3(midpoint), Utils.VectorToVector3(pos2), wheel.CFrame.RightVector)
			local LODPart = Utils.createpart() :: BasePart
			LODPart.Parent = workspace.Terrain
			LODPart.CFrame = targetcf
			LODPart.Size = Vector3.new(
				TrackObject.track_settings.LowDetailPartHeight :: number,
				TrackObject.track_settings.LowDetailPartWidth :: number,
				vector.magnitude(p2 - pos2)
			)
			Utils.weldconstaint(LODPart, TrackObject.variables.MainPart :: BasePart)
			table.insert(TrackObject.variables.LODParts, LODPart)
		else
			local p1 = currentPoint[1] :: vector
			local wheel = currentPoint[2] :: BasePart

			local pos2 = nextpoint[1] :: vector
			local midpoint = (p1 + pos2) / 2
			local targetcf =
				CFrame.lookAt(Utils.VectorToVector3(midpoint), Utils.VectorToVector3(pos2), wheel.CFrame.RightVector)
			local LODPart = Utils.createpart() :: BasePart
			LODPart.Parent = workspace.Terrain
			LODPart.CFrame = targetcf
			LODPart.Size = Vector3.new(
				TrackObject.track_settings.LowDetailPartHeight :: number,
				TrackObject.track_settings.LowDetailPartWidth :: number,
				vector.magnitude(p1 - pos2)
			)
			Utils.weldconstaint(LODPart, TrackObject.variables.MainPart :: BasePart)
			table.insert(TrackObject.variables.LODParts, LODPart)
		end
	end
end

function Update(dt: number, parallel: boolean)
	local temp: any = {}

	local bulkmove: { Parts: { BasePart }, CFrames: { CFrame } } = {
		Parts = {},
		CFrames = {},
	}

	local bulkmove_middletread: { Parts: { BasePart }, CFrames: { CFrame } } = {
		Parts = {},
		CFrames = {},
	}

	if TrackObject.IsActive == true then
		local CameraPosition = Camera.CFrame.Position
		local distance = (CameraPosition - TrackObject.variables.MainPart.Position).Magnitude
		local currentGraphicsLevel = UserSettings().GameSettings.SavedQualityLevel
		if distance > TrackObject.LODDistance or currentGraphicsLevel == Enum.SavedQualitySetting.QualityLevel1 then
			if not TrackObject.variables.LodActivated then
				TrackObject.variables.LodActivated = true

				for _, lodtread in ipairs(TrackObject.variables.LODParts) do
					temp[lodtread] = 0
				end

				if TrackObject.track_settings.MiddleTrack then
					for tread: any, middletread in pairs(TrackObject.variables.MiddleTracks) do
						if TrackObject.variables.IsAModel then
							table.insert(bulkmove.Parts, tread.Main :: BasePart)
						else
							table.insert(bulkmove.Parts, tread :: BasePart)
						end
						table.insert(bulkmove.CFrames, CFrame.new(0, -50, 0))

						table.insert(bulkmove.Parts, middletread.Main :: BasePart)
						table.insert(bulkmove.CFrames, CFrame.new(0, -50, 0))
					end
				else
					for _, tread: { trackpart: Model | string | BasePart } in ipairs(TrackObject.variables.Treads) do
						if TrackObject.variables.IsAModel then
							local model = tread.trackpart :: any
							table.insert(bulkmove.Parts, model.Main :: BasePart)
						else
							table.insert(bulkmove.Parts, tread.trackpart :: BasePart)
						end
						table.insert(bulkmove.CFrames, CFrame.new(0, -50, 0))
					end
				end
			end
		else
			if TrackObject.variables.LodActivated then
				TrackObject.variables.LodActivated = false

				for _, lodtread in ipairs(TrackObject.variables.LODParts) do
					temp[lodtread] = 1
				end
			end
		end

		if not TrackObject.variables.LodActivated then
			local Points = Utils.returnpoints(TrackObject.variables.Wheels)
			local lengthtable, totallength = Utils.GetTotalLength(Points)

			local numberofparts = math.ceil(totallength / TrackObject.track_settings.TrackLength)
			local difference = numberofparts - #TrackObject.variables.Treads
			local speed = (TrackObject.Speed :: number * dt) / totallength
			TrackObject.variables.offset = (TrackObject.variables.offset :: number + speed :: number) % 1

			if difference >= 1 then
				for _ = 1, difference do
					local data = {
						trackpart = "create",
					}
					table.insert(TrackObject.variables.Treads, data)
				end
			elseif difference <= -1 then
				local partstodelete = math.abs(difference)
				for _ = 1, partstodelete do
					local tread = TrackObject.variables.Treads[#TrackObject.variables.Treads]
					temp[tread.trackpart] = { "destroy", #TrackObject.variables.Treads } :: { string | number }
					table.remove(TrackObject.variables.Treads, #TrackObject.variables.Treads)
				end
			end

			for segment, tread: { trackpart: Model | string | BasePart } in ipairs(TrackObject.variables.Treads) do
				local t1 = (((segment - 1) / numberofparts) + TrackObject.variables.offset) % 1
				local t2 = ((segment / numberofparts) + TrackObject.variables.offset) % 1

				local Pos1, Face = Utils.lerpthroughpoints(t1, lengthtable, totallength)
				local Pos2 = Utils.lerpthroughpoints(t2, lengthtable, totallength)

				local midpoint = (Pos1 + Pos2) / 2
				local targetCF = CFrame.lookAt(midpoint, Pos2, Face)
				if typeof(tread.trackpart) ~= "string" then
					if TrackObject.variables.IsAModel then
						local model = tread.trackpart :: any
						table.insert(bulkmove.Parts, model.Main :: BasePart)
					elseif typeof(tread.trackpart) == "string" and tread.trackpart == "create" then
						local part = tread.trackpart :: BasePart
						table.insert(bulkmove.Parts, part :: BasePart)
					end

					if TrackObject.track_settings.MiddleTrack then
						local t3 = ((((segment + 1) % numberofparts) / numberofparts) + TrackObject.variables.offset) % 1
						local Pos3, Face2 = Utils.lerpthroughpoints(t3, lengthtable, totallength)

						local midpoint2 = (Pos2 + Pos3) / 2
						local middlepoint = (midpoint + midpoint2) / 2

						local middlecf = CFrame.lookAt(middlepoint, Pos3, Face2)
						local middletrack = TrackObject.variables.MiddleTracks[tread.trackpart]

						table.insert(bulkmove_middletread.Parts, middletrack.Main)
						table.insert(bulkmove_middletread.CFrames, middlecf)
					end
				else
					if not TrackObject.track_settings.MiddleTrack then
						table.insert(temp, { targetCF, segment }:: { CFrame | number })
					else
						local t3 = ((((segment + 1) % numberofparts) / numberofparts) + TrackObject.variables.offset) % 1
						local Pos3, Face2 = Utils.lerpthroughpoints(t3, lengthtable, totallength)

						local midpoint2 = (Pos2 + Pos3) / 2
						local middlepoint = (midpoint + midpoint2) / 2
						temp[tread.trackpart] =
							{ targetCF, segment, { middlepoint, Pos3, Face2 } } :: { CFrame | number | { Vector3 } }
					end
				end
				table.insert(bulkmove.CFrames, targetCF)
			end
		end
	end

	for value, data in pairs(temp) do
		if typeof(data) == "table" then
			if typeof(data[1]) == "CFrame" then
				local segment = data[2] :: number
				local middlecf = data[3] :: { Vector3 }

				local TrackPart = TrackObject.track_settings.TrackModel:Clone() :: any
				TrackPart.Parent = TracksFolder
				TrackPart.Name = "trackpart_" .. tostring(segment)

				if TrackObject.track_settings.MiddleTrack then
					local MiddleTrack = TrackObject.track_settings.MiddleTrack:Clone()
					MiddleTrack.Parent = TracksFolder
					MiddleTrack.Name = "middletrack_" .. tostring(segment)
					TrackObject.variables.MiddleTracks[TrackPart] = MiddleTrack
					table.insert(bulkmove_middletread.Parts, MiddleTrack.Main :: BasePart)
					table.insert(bulkmove_middletread.CFrames, CFrame.lookAt(middlecf[1], middlecf[2], middlecf[3]))
				end

				if TrackObject.variables.IsAModel then
					local model = TrackPart :: any
					table.insert(bulkmove.Parts, model.Main :: BasePart)
				else
					table.insert(bulkmove.Parts, TrackPart :: BasePart)
				end

				local treadlist = TrackObject.variables.Treads
				treadlist[segment].trackpart = TrackPart
			elseif typeof(data[1]) == "string" then
				if data[1] == "destroy" then
					if typeof(value) ~= "string" then
						value:Destroy()
						if TrackObject.variables.MiddleTracks[value] then
							local middletrack = TrackObject.variables.MiddleTracks[value]
							middletrack:Destroy()
						end
					else
						table.remove(TrackObject.variables.Treads, data[2])
					end
				end
			end
		elseif typeof(data) == "number" then
			value.Transparency = data
		end
	end

	if #bulkmove.CFrames == #bulkmove.Parts then
		workspace:BulkMoveTo(bulkmove.Parts, bulkmove.CFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end

	if #bulkmove_middletread.CFrames == #bulkmove_middletread.Parts then
		workspace:BulkMoveTo(
			bulkmove_middletread.Parts,
			bulkmove_middletread.CFrames,
			Enum.BulkMoveMode.FireCFrameChanged
		)
	end
end

-- Module
local module = {}

function module.AddTrack(TrackSettings: TypeDef.TrackSettings, WheelParts: {BasePart})
	local object = {
		IsActive = false,
		Speed = 0,
		LODDistance = 100,
		TrackSettings = TrackSettings,
		Event = nil :: RBXScriptConnection?,
		Variables = {
			IsAModel = false,
			offset = 0,
			Wheels = {},
			Treads = {},
			MiddleTracks = {},
			MainPart = nil :: BasePart?,
			LODParts = {},
			LodActivated = false,
		},
	}

	if TrackSettings.TrackModel then
		object.Variables.IsAModel = TrackSettings.TrackModel:IsA("Model")
	end

	InitTrackObject(object, WheelParts)
	return object
end

function module.UpdataData(data: any)
	local TrackObject = TrackObjects[data.ID]

	if not TrackObject then
		return
	end

	for name, value in data do
		if TrackObject[name] ~= nil then
			TrackObject[name] = value
		end
	end

	if TrackObject.IsActive == true then
		if TrackObject.Variables.LodActivated then
			for _, lodtread in TrackObject.Variables.LODParts do
				lodtread.Transparency = 0
			end
		end

		for _, tread in TrackObject.Variables.Treads do
			local TrackPart = tread.TrackPart
			if typeof(TrackPart) ~= "string" then
				if TrackPart:IsA("Model") then
					for _, parts in ipairs(TrackPart:GetDescendants()) do
						if parts:IsA("BasePart") then
							parts.Transparency = 0
						end
					end
				else
					TrackPart.Transparency = 0
				end
			end
		end
		if TrackObject.track_settings.MiddleTrack then
			for _, middletrack in pairs(TrackObject.variables.MiddleTracks) do
				for _, parts in ipairs(middletrack:GetDescendants()) do
					if parts:IsA("BasePart") then
						parts.Transparency = 0
					end
				end
			end
		end
	else
		for _, lodtread in ipairs(TrackObject.variables.LODParts) do
			lodtread.Transparency = 1
		end
		for _, tread in ipairs(TrackObject.variables.Treads) do
			local trackpart = tread.trackpart
			if typeof(trackpart) ~= "string" then
				if trackpart:IsA("Model") then
					for _, parts in ipairs(trackpart:GetDescendants()) do
						if parts:IsA("BasePart") then
							parts.Transparency = 1
						end
					end
				else
					trackpart.Transparency = 1
				end
			end
		end

		if TrackObject.track_settings.MiddleTrack then
			for _, middletrack in pairs(TrackObject.variables.MiddleTracks) do
				for _, parts in ipairs(middletrack:GetDescendants()) do
					if parts:IsA("BasePart") then
						parts.Transparency = 1
					end
				end
			end
		end
	end
end

function trackclass:destroy()
	for _, v in pairs(TrackObject.variables.Treads) do
		if v.trackpart then
			if typeof(v.trackpart) ~= "string" then
				v.trackpart:Destroy()
			end
		end
	end

	for _, v in pairs(TrackObject.variables.MiddleTracks) do
		if v then
			v:Destroy()
		end
	end

	for _, lodpart in ipairs(TrackObject.variables.LODParts) do
		if lodpart then
			lodpart:Destroy()
		end
	end
	table.clear(TrackObject.variables.Treads)
	table.clear(TrackObject.variables.MiddleTracks)
	table.clear(TrackObject.variables.LODParts)

end

function module.Init()
	if Connection then
		return
	end

	Connection = RS.RenderStepped:Connect(function()

	end)
end

return module