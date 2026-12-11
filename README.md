# RbxTrackSystem2

A client-side tank track renderer for Roblox, driven by a shared serial simulation.

## Quick start

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TrackRenderer = require(ReplicatedStorage.Modules.TrackRenderer)

TrackRenderer.Init()

local settings = TrackRenderer.NewSettings()
settings.TrackModel = ReplicatedStorage.Tracks.SimpleTrack
settings.TrackLength = 0.65

local track = TrackRenderer.new(settings, workspace.Tank:GetChildren())

TrackRenderer.UpdateData({
    ID = track.ID,
    Speed = 0.05,
    IsActive = true,
})
```

## Features

- One shared simulation for all tracks.
- Track data records managed through a small module-level API.
- Batched tread movement with `BulkMoveTo()`.
- Detailed treads with generated low-detail geometry.

## Documentation

See the [API Reference](docs/api-reference.md) for function signatures, settings, track properties, and setup requirements.

Use the API from a `LocalScript`. Call `TrackRenderer.Init()` before creating tracks.
