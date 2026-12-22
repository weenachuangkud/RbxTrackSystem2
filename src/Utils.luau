local module = {}

export type Point = { [number]: number | boolean | { BasePart | vector } }

export type PrePoint = {
	vector | BasePart
}

local AdormentsFolder = workspace.Terrain:FindFirstChild("Adorments")
if not AdormentsFolder then
    AdormentsFolder = Instance.new("Folder")
    AdormentsFolder.Name = "Adorments"
    AdormentsFolder.Parent = workspace.Terrain
end

function module.GetVectorIntersection(pos1, d1, pos2, d2, over): vector?
	local cross = vector.cross(d1, d2)
	local dot = vector.dot(d1, d2)
	if vector.magnitude(cross) < 1e-6 then
		return nil
	end

	if over == nil then
		if dot > 0.9  then
			return nil
		end
	end

	local p1p2 = pos2 - pos1
	local t = vector.magnitude(vector.cross(p1p2, d2)) / vector.magnitude(cross)
	local intersection = pos1 + d1 * t
	return intersection
end

function module.DebugSphere(name, pos, color, radius)
	if AdormentsFolder:FindFirstChild(name) then
		local adore: SphereHandleAdornment = AdormentsFolder[name]
		adore.CFrame = pos
	else
		module.CreateAdornment(name, radius, pos, color)
	end
end

function module.DebugArrow(name, pos: vector, dir: vector, color, length: number)
	if AdormentsFolder:FindFirstChild(name) then
		local adore: Part = AdormentsFolder[name]
		local newdir = vector.normalize(dir) * length
		local newpos = pos + newdir
		local midpoint = (pos + newpos) / 2

		adore.CFrame = CFrame.lookAt(module.VectorToVector3(midpoint), module.VectorToVector3(newpos))
	else
		module.CreateArrow(name, pos, dir, color, length)
	end
end

function module.CreatePart()
	local part = Instance.new("Part")
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Parent = workspace.Terrain
	part.Color = Color3.new(0,0,0)
	return part
end

function module.GetExternalTangentPoint(c1pos: vector, radi1: number, c2pos: vector, radi2: number, rv: vector): (vector, vector)
	local dir = c1pos - c2pos
	local distance = vector.magnitude(dir)

	if distance < math.abs(radi1 - radi2) then
		return vector.create(0,0,0), vector.create(0,0,0)
	end
	local u = vector.normalize(dir)
	local costheta = (radi1 - radi2) / distance
	local sinthera = math.sqrt(1 - costheta^2)
	local n0 = vector.normalize(vector.cross(rv, u))
	local n = u * costheta + n0 * sinthera
	local t1 = c1pos - radi1 * n
	local t2 = c2pos - radi2 * n
	return t1, t2
end

function module.WeldConstraint(p0: BasePart, p1: BasePart): WeldConstraint
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = p0
	weld.Part1 = p1
	weld.Parent = p0
	return weld
end

--mainly used for debugging
function module.CreateAdornment(name: string, raidus: number, CF: CFrame, color: Color3): BasePart
	local SphereAdornment = Instance.new("SphereHandleAdornment")
	SphereAdornment.Name = name
	SphereAdornment.Radius = raidus
	SphereAdornment.Adornee = workspace.Terrain
	SphereAdornment.Parent = AdormentsFolder
	SphereAdornment.CFrame = CF
	SphereAdornment.Color3 = color
	SphereAdornment.ZIndex = 1
	SphereAdornment.Transparency = 0.5
	SphereAdornment.AlwaysOnTop = true
	return SphereAdornment
end

function module.CreateArrow(name: string, pos, dir, color: Color3, length): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Size = Vector3.new(0.1,0.1,length)
	part.CFrame = CFrame.new(pos, pos + dir)
	part.Color = color
	part.Anchored = true
	part.CanCollide = false
	part.Parent = AdormentsFolder
	return part
end

function module.Vector3ToVector(v: Vector3): vector
	return vector.create(v.X, v.Y, v.Z)
end

function module.VectorToVector3(v: vector): Vector3
	return Vector3.new(v.x, v.y, v.z)
end

function module.ReturnPoints(Wheels: { BasePart }, WheelTypes: { boolean }?, TrackOffset: number?): { PrePoint }
	local Points: { PrePoint } = {}
	local trackOffset = TrackOffset or 0
	local lastpos: vector? = nil
	for index, wheel in ipairs(Wheels) do
		local nextindex = index + 1
		if nextindex > #Wheels then
			nextindex = 1
		end

		local nextwheel = Wheels[nextindex]
		local hasType = if WheelTypes then WheelTypes[index] else wheel.Name:split("_")[2] ~= nil
		local nextHasType = if WheelTypes then WheelTypes[nextindex] else nextwheel.Name:split("_")[2] ~= nil
		local rightvector = wheel.CFrame.RightVector
		local wheelRadius = wheel.Size.Z / 2 + trackOffset
		local nextWheelRadius = nextwheel.Size.Z / 2 + trackOffset
		assert(wheelRadius > 0 and nextWheelRadius > 0, "TrackOffset makes a wheel radius zero or negative")

		local Pos1, Pos2 = module.GetExternalTangentPoint(
			module.Vector3ToVector(wheel.Position),
			wheelRadius,
			module.Vector3ToVector(nextwheel.Position),
			nextWheelRadius,
			module.Vector3ToVector(rightvector)
		)

		if hasType then
			if lastpos then
				Points[#Points + 1] = {
					lastpos,
					Pos1,
					wheel,
					nextwheel,
				} :: PrePoint
				lastpos = Pos2
			else
				local lastindex = index - 1
				if lastindex < 1 then
					lastindex = #Wheels
				end
				local lastwheel = Wheels[lastindex]
				local _, pos2 = module.GetExternalTangentPoint(
					module.Vector3ToVector(lastwheel.Position),
					lastwheel.Size.Z / 2 + trackOffset,
					module.Vector3ToVector(wheel.Position),
					wheel.Size.Z / 2 + trackOffset,
					module.Vector3ToVector(rightvector)
				)

				Points[#Points + 1] = {
					pos2,
					Pos1,
					wheel,
					lastwheel,
				} :: PrePoint
			end
		end

		if not nextHasType then
			table.insert(Points, { Pos2, wheel } :: PrePoint)
		end
		if index == #Wheels then
			local firstpoint = Points[1]
			if #firstpoint > 2 then
				table.insert(Points, { firstpoint[1], firstpoint[3] })
			else
				table.insert(Points, { firstpoint[1], firstpoint[2] })
			end
		end
		lastpos = Pos2
	end
	return Points
end

function module.CreateCircularArc(center: vector, point1: vector, point2: vector, radius: number, lookVector: vector, t, longway: boolean?): vector
	lookVector = lookVector * -1
	local v1 = vector.normalize(point1 - center)
	local v2 = vector.normalize(point2 - center)
	local angle = -math.acos(vector.dot(v1, v2))
	local cross = vector.cross(v1, v2)
	
	if vector.dot(cross, lookVector) < 0 then
		angle = -angle
	end

	local theta = angle * t
	local rotatedPoint = center + (v1 * radius * math.cos(theta)) + (vector.cross(v1, lookVector) * radius * math.sin(theta))
	return rotatedPoint
end

function GetLength(a: vector, b: vector, c: BasePart): ( Point, number)
	local len = vector.magnitude(b - a)
	local data = {
		len,
		false,
		{a, b, c}
	} :: Point

	return data, len
end

function module.GetTotalLength(points: {PrePoint}, TrackOffset: number?): ({ Point }, number)
    local trackOffset = TrackOffset or 0
    local legnthtable = {}
    local totallength = 0

    for i = 1, #points - 1 do
		local currentPoint = points[i]
		local nextpoint = points[i + 1]
		if #currentPoint > 2 then
			local p1: vector = currentPoint[1] :: vector
			local p2: vector = currentPoint[2] :: vector
			local wheel: BasePart = currentPoint[3] :: BasePart
			local nextwheel: BasePart = currentPoint[4] :: BasePart
			local raidus = wheel.Size.Z / 2 + trackOffset

			local v1 = vector.normalize(p1 - module.Vector3ToVector(wheel.Position))
			local v2 = vector.normalize(p2 - module.Vector3ToVector(wheel.Position))

			local angle = math.acos(math.clamp(vector.dot(v1, v2), -1, 1))
			local arcLength = angle * raidus
			if arcLength ~= arcLength then
				arcLength = 0
			end

			local arcdata = {
				arcLength,
				true,
				{wheel, p1, p2, nextwheel} :: {BasePart | vector},
			} :: Point

			totallength += arcLength
			table.insert(legnthtable, arcdata)

			if #nextpoint > 2 then
				local data, len = GetLength(p2, nextpoint[1] :: vector, nextpoint[3])
				table.insert(legnthtable, data)
        		totallength += len
			else
				local data, len = GetLength(p2, nextpoint[1], nextpoint[2])
				table.insert(legnthtable, data)
        		totallength += len
			end
		else
			if #nextpoint > 2 then
				local data, len = GetLength(currentPoint[1], nextpoint[1] :: vector, nextpoint[3])
				table.insert(legnthtable, data)
        		totallength += len
			else
				local data, len = GetLength(currentPoint[1], nextpoint[1], nextpoint[2])
				table.insert(legnthtable, data)
        		totallength += len
			end
		end
    end

    local cumulativeLength = 0
    for _, segment in ipairs(legnthtable) do
        cumulativeLength += segment[1] :: number
        segment[4] = cumulativeLength
    end

    return legnthtable, totallength
end

function module.LerpThroughPoints(t: number, lengthtable: { Point }, totallength: number, TrackOffset: number?): (Vector3, Vector3)
	if #lengthtable == 0 or totallength <= 0 then
		return Vector3.zero, Vector3.zero
	end

	local target = (t % 1) * totallength
	local low = 1
	local high = #lengthtable

	while low < high do
		local middle = math.floor((low + high) / 2)
		local segmentEnd = lengthtable[middle][4] :: number

		if segmentEnd <= target then
			low = middle + 1
		else
			high = middle
		end
	end

	local segment = lengthtable[low]
	local previousLength = if low > 1 then lengthtable[low - 1][4] :: number else 0
	local segmentLength = segment[1] :: number
	if segmentLength <= 1e-8 then
		return Vector3.zero, Vector3.zero
	end

	local segmentT = math.clamp((target - previousLength) / segmentLength, 0, 1)
	local isCurve = segment[2] :: boolean
	local pointData = segment[3] :: { BasePart | vector }

	if isCurve then
		local p1 = pointData[2] :: vector
		local p2 = pointData[3] :: vector
		local wheel = pointData[1] :: BasePart
		local radius = wheel.Size.Z / 2 + (TrackOffset or 0)

		local arcPoint = module.CreateCircularArc(
			module.Vector3ToVector(wheel.Position),
			p1,
			p2,
			radius,
			module.Vector3ToVector(wheel.CFrame.RightVector),
			segmentT
		)

		return module.VectorToVector3(arcPoint), wheel.CFrame.RightVector
	end

	local p1 = pointData[1] :: vector
	local p2 = pointData[2] :: vector
	local wheel = pointData[3] :: BasePart

	return p1:Lerp(p2, segmentT), wheel.CFrame.RightVector
end

local function ResolveWheelKeys(wheels: { BasePart }, key: string, settingName: string): { number }?
	if type(key) ~= "string" then
		warn(("[TrackRenderer] %s wheel keys must be strings."):format(settingName))
		return nil
	end

	local indexString, expectedName = string.match(key, "^(%d+)_(.+)$")
	if indexString then
		local index = tonumber(indexString)
		local wheel = index and wheels[index]
		if not wheel then
			warn(("[TrackRenderer] %s references missing wheel index '%s'."):format(settingName, indexString))
			return nil
		end

		local actualName = string.match(wheel.Name, "^%d+_(.+)$")
		if expectedName ~= actualName then
			warn(("[TrackRenderer] %s key '%s' does not match wheel '%s'."):format(settingName, key, wheel.Name))
			return nil
		end

		return { index }
	end

	if string.match(key, "^%d+$") then
		local index = tonumber(key)
		if index and wheels[index] then
			return { index }
		end

		warn(("[TrackRenderer] %s references missing wheel index '%s'."):format(settingName, key))
		return nil
	end

	local matches = {}
	for index, wheel in wheels do
		local actualName = string.match(wheel.Name, "^%d+_(.+)$")
		if actualName == key then
			table.insert(matches, index)
		end
	end

	if #matches == 0 then
		warn(("[TrackRenderer] %s references unknown wheel '%s'."):format(settingName, key))
		return nil
	end

	return matches
end

function module.ResolveGroundCheckWheels(
	wheels: { BasePart },
	blacklist: { string }?,
	overrides: { [string]: { { Offset: Vector3?, Direction: Vector3? } } }?
)
	local blacklisted = {}
	local resolvedOverrides = {}

	if blacklist then
		for _, key in blacklist do
			local indices = ResolveWheelKeys(wheels, key, "GroundCheckBlacklist")
			if not indices then
				return {}
			end

			for _, index in indices do
				blacklisted[index] = true
			end
		end
	end

	if overrides then
		for key, samples in overrides do
			local indices = ResolveWheelKeys(wheels, key, "GroundCheckOverrides")
			if not indices then
				return {}
			end
			assert(type(samples) == "table" and #samples > 0, "GroundCheckOverrides entries must contain at least one sample")

			for _, sample in samples do
				assert(type(sample) == "table", "Ground-check samples must be tables")
				assert(sample.Offset == nil or typeof(sample.Offset) == "Vector3", "Ground-check sample Offset must be a Vector3")
				assert(sample.Direction == nil or (typeof(sample.Direction) == "Vector3" and sample.Direction.Magnitude > 0), "Ground-check sample Direction must be a non-zero Vector3")
				assert(sample.GroundOffset == nil or type(sample.GroundOffset) == "number", "Ground-check sample GroundOffset must be a number")
			end

			for _, index in indices do
				if resolvedOverrides[index] then
					warn(("[TrackRenderer] GroundCheckOverrides contains multiple keys for wheel '%s'."):format(wheels[index].Name))
					return {}
				end
				resolvedOverrides[index] = samples
			end
		end
	end

	local resolved = {}
	for index, wheel in wheels do
		if not blacklisted[index] then
			table.insert(resolved, {
				Index = index,
				Wheel = wheel,
				Samples = resolvedOverrides[index],
			})
		end
	end

	return resolved
end

function module.GetGroundCheck(
	wheelConfigs,
	raycastParams: RaycastParams,
	groundCheckDistance: number?
)
	local distance = math.max(groundCheckDistance or 5, 0)
	local results = {}

	if distance <= 0 then
		return results
	end

	for _, wheelConfig in wheelConfigs do
		local wheel = wheelConfig.Wheel
		local samples = wheelConfig.Samples
		if not samples then
			samples = {
				{
					Offset = Vector3.new(0, -wheel.Size.Y * 0.5, 0),
					Direction = -Vector3.yAxis,
				},
			}
		end

		for sampleIndex, sample in samples do
			local offset = sample.Offset or Vector3.zero
			local worldDirection = sample.Direction or -Vector3.yAxis
			local origin = wheel.Position + offset
			local direction = worldDirection.Unit * distance
			local result = workspace:Raycast(origin, direction, raycastParams)

			table.insert(results, {
				Wheel = wheel,
				WheelIndex = wheelConfig.Index,
				SampleIndex = sampleIndex,
				Origin = origin,
				Direction = direction,
				Result = result,
				HitPosition = if result then result.Position else nil,
				-- Normal = if result then result.Normal else nil,
				GroundOffset = sample.GroundOffset or 0,
			})
		end
	end

	return results
end

local GroundDebugFolder: Folder? = nil
local GroundDebugByID = {}

local function GetGroundDebugFolder(): Folder
	if GroundDebugFolder and GroundDebugFolder.Parent then
		return GroundDebugFolder
	end

	local folder = workspace.Terrain:FindFirstChild("GroundCheckDebug")
	if folder and folder:IsA("Folder") then
		GroundDebugFolder = folder
		return folder
	end

	folder = Instance.new("Folder")
	folder.Name = "GroundCheckDebug"
	folder.Parent = workspace.Terrain
	GroundDebugFolder = folder
	return folder
end

local function CreateDebugSphere(name: string, parent: Instance, color: Color3): SphereHandleAdornment
	local adornment = Instance.new("SphereHandleAdornment")
	adornment.Name = name
	adornment.Adornee = workspace.Terrain
	adornment.Radius = 0.15
	adornment.Color3 = color
	adornment.Transparency = 0
	adornment.ZIndex = 1
	adornment.AlwaysOnTop = true
	adornment.Parent = parent
	return adornment
end

local function CreateDebugRay(name: string, parent: Instance, color: Color3): CylinderHandleAdornment
	local adornment = Instance.new("CylinderHandleAdornment")
	adornment.Name = name
	adornment.Adornee = workspace.Terrain
	adornment.Radius = 0.04
	adornment.Color3 = color
	adornment.Transparency = 0
	adornment.ZIndex = 1
	adornment.AlwaysOnTop = true
	adornment.Parent = parent
	return adornment
end

function module.UpdateGroundCheckDebug(id: number, samples)
	local debugParts = GroundDebugByID[id]
	if not debugParts then
		local trackFolder = Instance.new("Folder")
		trackFolder.Name = tostring(id)
		trackFolder.Parent = GetGroundDebugFolder()
		debugParts = {
			Folder = trackFolder,
			Samples = {},
		}
		GroundDebugByID[id] = debugParts
	end

	for index, sample in samples do
		local sampleDebug = debugParts.Samples[index]
		if not sampleDebug then
			local sampleFolder = Instance.new("Folder")
			sampleFolder.Name = tostring(index)
			sampleFolder.Parent = debugParts.Folder
			sampleDebug = {
				Folder = sampleFolder,
				Origin = CreateDebugSphere("Origin", sampleFolder, Color3.fromRGB(255, 170, 0)),
				Ray = CreateDebugRay("Ray", sampleFolder, Color3.fromRGB(255, 60, 60)),
				Hit = CreateDebugSphere("Hit", sampleFolder, Color3.fromRGB(50, 255, 100)),
			}
			debugParts.Samples[index] = sampleDebug
		end

		local rayEnd = sample.HitPosition or (sample.Origin + sample.Direction)
		local rayVector = rayEnd - sample.Origin
		local visibleLength = rayVector.Magnitude
		local midpoint = (sample.Origin + rayEnd) * 0.5

		sampleDebug.Origin.CFrame = CFrame.new(sample.Origin)
		sampleDebug.Ray.Height = math.max(visibleLength, 0.01)
		sampleDebug.Ray.CFrame = CFrame.lookAt(midpoint, rayEnd)
		sampleDebug.Ray.Color3 = if sample.HitPosition then Color3.fromRGB(50, 255, 100) else Color3.fromRGB(255, 60, 60)
		sampleDebug.Hit.CFrame = CFrame.new(rayEnd)
		sampleDebug.Hit.Transparency = if sample.HitPosition then 0 else 1
	end

	for index = #samples + 1, #debugParts.Samples do
		local sampleDebug = debugParts.Samples[index]
		if sampleDebug then
			sampleDebug.Folder:Destroy()
			debugParts.Samples[index] = nil
		end
	end
end

function module.ClearGroundCheckDebug(id: number)
	local debugParts = GroundDebugByID[id]
	if not debugParts then
		return
	end

	debugParts.Folder:Destroy()
	GroundDebugByID[id] = nil
end

function module.GetGroundCorrection(
	position: Vector3,
	targetCFrame: CFrame,
	partSize: Vector3,
	groundSamples
): number
	local nearestSamples = {}
	for _, sample in groundSamples or {} do
		if sample.HitPosition and sample.Origin and sample.Wheel then
			local difference = sample.Origin - position
			local distance = Vector2.new(difference.X, difference.Z).Magnitude
			local influenceRadius = sample.Wheel.Size.Z * 0.5 + partSize.Z

			if distance <= influenceRadius then
				if #nearestSamples < 2 then
					table.insert(nearestSamples, {
						Distance = distance,
						GroundY = sample.HitPosition.Y + (sample.GroundOffset or 0),
					})
				else
					local farthestIndex = if nearestSamples[1].Distance > nearestSamples[2].Distance then 1 else 2
					if distance < nearestSamples[farthestIndex].Distance then
						nearestSamples[farthestIndex] = {
							Distance = distance,
							GroundY = sample.HitPosition.Y + (sample.GroundOffset or 0),
						}
					end
				end
			end
		end
	end

	if #nearestSamples == 0 then
		return 0
	end

	local groundY
	if #nearestSamples == 1 or nearestSamples[1].Distance < 1e-4 then
		groundY = nearestSamples[1].GroundY
	else
		local totalWeight = 0
		local weightedGroundY = 0

		for _, sample in nearestSamples do
			local weight = 1 / math.max(sample.Distance, 0.05)
			totalWeight += weight
			weightedGroundY += sample.GroundY * weight
		end

		groundY = weightedGroundY / totalWeight
	end

	local halfHeight = (
		math.abs(targetCFrame.RightVector.Y) * partSize.X
		+ math.abs(targetCFrame.UpVector.Y) * partSize.Y
		+ math.abs(targetCFrame.LookVector.Y) * partSize.Z
	) / 2

	local bottomY = position.Y - halfHeight
	return math.clamp(groundY - bottomY, 0, partSize.Z)
end


function module.GetGroundCorrectedPath(
	lengthTable,
	totalLength: number,
	trackOffset: number,
	offset: number,
	numberOfParts: number,
	partSize: Vector3,
	groundSamples,
	maxCorrectionDelta: number
): { Vector3 }
	local positions = table.create(numberOfParts)
	local corrections = table.create(numberOfParts)
	local smoothedCorrections = table.create(numberOfParts)

	for index = 1, numberOfParts do
		local t = (((index - 1) / numberOfParts) + offset) % 1
		local nextT = ((index / numberOfParts) + offset) % 1
		local position, face = module.LerpThroughPoints(t, lengthTable, totalLength, trackOffset)
		local nextPosition = module.LerpThroughPoints(nextT, lengthTable, totalLength, trackOffset)
		local targetCFrame = CFrame.lookAt(position, nextPosition, face)

		positions[index] = position
		corrections[index] = module.GetGroundCorrection(position, targetCFrame, partSize, groundSamples)
	end

	-- Filter isolated ray hits before applying them to the closed tread path.
	for index = 1, numberOfParts do
		local previousIndex = if index == 1 then numberOfParts else index - 1
		local nextIndex = index % numberOfParts + 1
		smoothedCorrections[index] = (
			corrections[previousIndex]
			+ corrections[index] * 2
			+ corrections[nextIndex]
		) * 0.25
	end

	-- Limit vertical change between connected tread centers.
	for _ = 1, 2 do
		for index = 1, numberOfParts do
			local nextIndex = index % numberOfParts + 1
			smoothedCorrections[nextIndex] = math.clamp(
				smoothedCorrections[nextIndex],
				smoothedCorrections[index] - maxCorrectionDelta,
				smoothedCorrections[index] + maxCorrectionDelta
			)
		end

		for index = numberOfParts, 1, -1 do
			local previousIndex = if index == 1 then numberOfParts else index - 1
			smoothedCorrections[previousIndex] = math.clamp(
				smoothedCorrections[previousIndex],
				smoothedCorrections[index] - maxCorrectionDelta,
				smoothedCorrections[index] + maxCorrectionDelta
			)
		end
	end

	local correctedPoints = table.create(numberOfParts)
	for index, position in positions do
		correctedPoints[index] = position + Vector3.new(0, smoothedCorrections[index], 0)
	end

	-- Rebuild the closed path at equal arc-length intervals so each tread
	-- uses the same shared endpoints and cannot bunch up at a corrected corner.
	local cumulativeLengths = table.create(numberOfParts + 1)
	cumulativeLengths[1] = 0
	local correctedLength = 0

	for index = 1, numberOfParts do
		local nextIndex = index % numberOfParts + 1
		correctedLength += (correctedPoints[nextIndex] - correctedPoints[index]).Magnitude
		cumulativeLengths[index + 1] = correctedLength
	end

	if correctedLength <= 1e-4 then
		return correctedPoints
	end

	local resampledPoints = table.create(numberOfParts)
	local segmentIndex = 1

	for index = 1, numberOfParts do
		local targetDistance = correctedLength * ((index - 1) / numberOfParts)

		while segmentIndex < numberOfParts and cumulativeLengths[segmentIndex + 1] < targetDistance do
			segmentIndex += 1
		end

		local startDistance = cumulativeLengths[segmentIndex]
		local segmentLength = cumulativeLengths[segmentIndex + 1] - startDistance
		local alpha = if segmentLength > 1e-4 then (targetDistance - startDistance) / segmentLength else 0
		local nextIndex = segmentIndex % numberOfParts + 1

		resampledPoints[index] = correctedPoints[segmentIndex]:Lerp(correctedPoints[nextIndex], alpha)
	end

	return resampledPoints
end

return module
