-- TrackRenderer test harness
-- Place this LocalScript in StarterPlayerScripts.
-- Expected setup:
--   workspace.Thing.Track
--   ReplicatedStorage.Modules.TrackRenderer
--   ReplicatedStorage.Tracks.SimpleTrackThin
--   ReplicatedStorage.Events.ev (RemoteEvent)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TrackRenderer = require(ReplicatedStorage.Modules.TrackRenderer)

local trackTemplate: Model = workspace.Thing.Track
local basePivot = trackTemplate:GetPivot()
local trackParent = trackTemplate.Parent

-- Grid configuration.
-- Padding is the empty space between neighboring rig bounding boxes.
local GRID_PADDING = Vector3.new(10, 8, 10)
local GRID_MAX_X = 4
local GRID_MAX_Z = 4
local MAX_TRACKS = 100

local _, gridSize = trackTemplate:GetBoundingBox()
local gridSpacing = gridSize + GRID_PADDING

local tracks = {}
local initialized = false
local currentSpeed = 0.05
local isRendering = true

local trackSettings = TrackRenderer.NewSettings()
trackSettings.TrackLength = 0.65
trackSettings.TrackModel = ReplicatedStorage.Tracks.SimpleTrackThin
trackSettings.LowDetailPartWidth = 3
trackSettings.LowDetailPartHeight = 0.3
trackSettings.MiddleTrack = nil

local function GetGridOffset(index: number): Vector3
	local column = index % GRID_MAX_X
	local row = math.floor(index / GRID_MAX_X) % GRID_MAX_Z
	local layer = math.floor(index / (GRID_MAX_X * GRID_MAX_Z))

	return Vector3.new(
		column * gridSpacing.X,
		layer * gridSpacing.Y,
		row * gridSpacing.Z
	)
end

local function RegisterTrack(rig: Model): boolean
	local success, handle = pcall(function()
		return TrackRenderer.new(trackSettings, rig:GetChildren())
	end)

	if not success then
		warn("[TrackRenderer] Failed to create track:", handle)
		return false
	end

	table.insert(tracks, {
		Handle = handle,
		Rig = rig,
	})

	TrackRenderer.UpdateData({
		ID = handle.ID,
		Speed = currentSpeed,
		IsActive = isRendering,
	})

	return true
end

local function CreateTracks(amount)
	if not initialized then
		warn("[TrackRenderer] Initialize before creating tracks")
		return
	end

	amount = math.floor(tonumber(amount) or 1)
	if amount < 1 then
		warn("[TrackRenderer] Amount must be at least 1")
		return
	end

	local available = MAX_TRACKS - #tracks
	if available <= 0 then
		warn("[TrackRenderer] Maximum track count reached:", MAX_TRACKS)
		return
	end

	local createAmount = math.min(amount, available)

	for _ = 1, createAmount do
		local index = #tracks
		local rig: Model

		if index == 0 then
			-- Use the original rig for the first slot.
			rig = trackTemplate
		else
			rig = trackTemplate:Clone()
			rig.Name = trackTemplate.Name .. "_Grid_" .. tostring(index + 1)
			rig.Parent = trackParent
		end

		rig:PivotTo(basePivot * CFrame.new(GetGridOffset(index)))

		if not RegisterTrack(rig) then
			if rig ~= trackTemplate then
				rig:Destroy()
			end

			break
		end
	end

	print(("[TrackRenderer] Created %d track(s). Total: %d"):format(createAmount, #tracks))
end

local function DestroyTracks()
	for _, track in ipairs(tracks) do
		if initialized then
			TrackRenderer.Destroy(track.Handle)
		end

		if track.Rig == trackTemplate then
			track.Rig:PivotTo(basePivot)
		else
			track.Rig:Destroy()
		end
	end

	table.clear(tracks)
	print("[TrackRenderer] Destroyed all tracks")
end

local function RemoveTrackRigs()
	for _, track in ipairs(tracks) do
		if track.Rig == trackTemplate then
			track.Rig:PivotTo(basePivot)
		else
			track.Rig:Destroy()
		end
	end

	table.clear(tracks)
end

local function InitSimulation(mode, workerCount)
	mode = string.lower(tostring(mode or "serial"))

	if mode ~= "serial" and mode ~= "parallel" then
		warn("[TrackRenderer] Mode must be 'serial' or 'parallel'")
		return
	end

	workerCount = math.floor(tonumber(workerCount) or 4)
	if mode == "parallel" and workerCount < 1 then
		warn("[TrackRenderer] Worker count must be at least 1")
		return
	end

	-- Keep the existing wheel rigs and their grid positions when switching modes.
	local existingRigs = {}
	for _, track in ipairs(tracks) do
		table.insert(existingRigs, track.Rig)
	end

	if initialized then
		TrackRenderer.Deinit()
		initialized = false
	end

	table.clear(tracks)

	if mode == "parallel" then
		TrackRenderer.Init({
			SimulationMode = "Parallel",
			WorkerCount = workerCount,
		})
	else
		TrackRenderer.Init()
	end

	initialized = true

	for _, rig in ipairs(existingRigs) do
		RegisterTrack(rig)
	end

	print("[TrackRenderer] Initialized:", mode)
end

local client_commands = {
	["/create"] = function(amount)
		CreateTracks(amount)
	end,

	["/speed"] = function(speed)
		local newSpeed = tonumber(speed)
		if not newSpeed then
			warn("Usage: /speed VALUE")
			return
		end

		currentSpeed = newSpeed
		for _, track in ipairs(tracks) do
			TrackRenderer.UpdateData({
				ID = track.Handle.ID,
				Speed = currentSpeed,
			})
		end

		print("[TrackRenderer] Speed:", currentSpeed)
	end,

	["/render"] = function()
		isRendering = true
		for _, track in ipairs(tracks) do
			TrackRenderer.UpdateData({
				ID = track.Handle.ID,
				IsActive = true,
			})
		end
		print("[TrackRenderer] Rendering enabled")
	end,

	["/stoprendering"] = function()
		isRendering = false
		for _, track in ipairs(tracks) do
			TrackRenderer.UpdateData({
				ID = track.Handle.ID,
				IsActive = false,
			})
		end
		print("[TrackRenderer] Rendering disabled")
	end,

	["/destroy"] = function()
		DestroyTracks()
	end,

	["/init"] = function(mode, workerCount)
		InitSimulation(mode, workerCount)
	end,

	["/deinit"] = function()
		if initialized then
			TrackRenderer.Deinit()
			initialized = false
		end

		RemoveTrackRigs()
		print("[TrackRenderer] Deinitialized")
	end,

	["/help"] = function()
		print(([[
========== TrackRenderer Commands ==========

/create [amount]       Create track rigs in a 3D grid.
/speed VALUE           Change the speed of all tracks.
/render                Activate all tracks.
/stoprendering         Deactivate all tracks.
/destroy               Destroy all tracks, keep simulation initialized.
/init serial           Initialize or switch to Serial mode.
/init parallel [count] Initialize or switch to Parallel mode.
/deinit                Shut down simulation and remove generated rigs.
/help                  Display this command list.

Grid configuration:
Padding: %s
Maximum X columns: %d
Maximum Z rows: %d
Maximum tracks: %d

Open F9 > Client to view this output.
============================================
]]):format(tostring(GRID_PADDING), GRID_MAX_X, GRID_MAX_Z, MAX_TRACKS))
	end,
}

ReplicatedStorage.Events.ev.OnClientEvent:Connect(function(command, ...)
	local callback = client_commands[command]

	if callback then
		callback(...)
	else
		warn("[TrackRenderer] Unknown command:", command, "Use /help")
	end
end)

InitSimulation("serial")
CreateTracks(1)
