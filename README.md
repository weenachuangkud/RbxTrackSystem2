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
settings.TrackOffset = 0
settings.GroundCheck = true
settings.GroundCheckDistance = 5
settings.GroundCheckHeight = 0.1
settings.GroundCheckBlacklist = { "1_Idler" }
settings.GroundCheckOverrides = {
    ["2_RoadWheel"] = {
        {
            Offset = Vector3.zero,
            Direction = -Vector3.yAxis,
        },
        {
            Offset = Vector3.new(0, -0.5, 0),
            Direction = Vector3.yAxis,
        },
    },
}
settings.GroundCheckDebug = true
settings.GroundOffset = 0.1

local track = TrackRenderer.new(settings, workspace.Tank:GetChildren())

TrackRenderer.UpdateData({
    ID = track.ID,
    Speed = 0.05,
    IsActive = true,
})

```

## Per-wheel ground checks

When `GroundCheck` is enabled, every wheel is checked by default. Use
`GroundCheckBlacklist` to exclude wheels and `GroundCheckOverrides` to define
one or more local-space ray samples for a specific wheel.

Wheel keys support three formats:

- `"1"`: wheel at index 1.
- `"1_Idler"`: wheel at index 1, verifying that its name suffix is `Idler`.
- `"Idler"`: find wheels by their name suffix. In the blacklist, every wheel
  with that suffix is excluded. In overrides, duplicate suffixes are ambiguous
  and produce a warning; that override is not applied.

Each sample's `Offset` and `Direction` are local to the wheel and are
transformed through its current `CFrame`. Direction defaults to local
`-Vector3.yAxis`. The global `GroundCheckDistance` controls ray length.
`GroundCheckHeight` adjusts the default sample's local Y offset; explicit
override offsets are used as supplied.

```lua
settings.GroundCheck = true
settings.GroundCheckBlacklist = { "1", "2_Idler" }

settings.GroundCheckOverrides = {
    ["3_RoadWheel"] = {
        {
            Offset = Vector3.zero,
            Direction = -Vector3.yAxis,
        },
        {
            Offset = Vector3.new(0, -0.5, 0),
            Direction = Vector3.yAxis,
        },
    },
}
```

Each tread section uses the nearest successful ground sample in the horizontal
plane for its correction. This avoids using one global ground height for the
entire track. Debug mode displays each configured ray sample.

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
- Batched tread movement using `BulkMoveTo()`.
- Detailed treads with generated low-detail geometry.
- Optional per-wheel, multi-sample ground checks to reduce tread clipping.
- Optional ground-check debug visualization showing the ray origin, direction, and hit or miss.
- Automatic or forced low-detail rendering.

## Documentation

See the [API Reference](docs/api-reference.md) for function signatures, settings, track properties, and setup requirements.

Use the API from a `LocalScript`. Call `TrackRenderer.Init()` before creating tracks.
