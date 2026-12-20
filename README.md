# RbxTrackSystem2

A client-side tank track renderer for Roblox, with shared serial or Actor-based parallel simulation.

## Quick start

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TrackRenderer = require(ReplicatedStorage.Modules.TrackRenderer)

TrackRenderer.Init()

local settings = TrackRenderer.NewSettings()
settings.TrackModel = ReplicatedStorage.Tracks.SimpleTrack
settings.TrackLength = 0.65
settings.TreadMode = "Motor6D" -- optional; default is "BulkMoveTo"
settings.TrackOffset = 0
settings.GroundCheck = true
settings.GroundCheckDistance = 5
settings.GroundCheckHeight = 0.1
settings.GroundCheckDebug = true
settings.GroundOffset = 0.1

local track = TrackRenderer.new(settings, workspace.Tank:GetChildren())

TrackRenderer.UpdateData({
    ID = track.ID,
    Speed = 0.05,
    IsActive = true,
})

```

## Parallel simulation

Parallel Luau is optional. Select it when initializing:

```lua
TrackRenderer.Init({
    SimulationMode = "Parallel",
    WorkerCount = 4,
})
```

## Force low-detail rendering

```lua
TrackRenderer.UpdateData({
    ID = track.ID,
    ForceLOD = true,
})
```

Set `ForceLOD` to `false` to return to automatic LOD.

## Features

- Shared serial or VMsDispatcher-based parallel simulation.
- Track handles managed through a module-level API.
- Batched tread movement using `BulkMoveTo()` by default, with optional Motor6D tread animation in both Serial and Parallel modes.
- Detailed treads with generated low-detail geometry.
- Optional one-ray-per-track ground checks to reduce tread clipping.
- Optional ground-check debug visualization showing the ray origin, direction, and hit or miss.
- Automatic or forced low-detail rendering.

## Documentation

See the [API Reference](docs/api-reference.md) for function signatures, settings, track properties, and setup requirements.

Use the API from a `LocalScript`. Call `TrackRenderer.Init()` before creating tracks.
