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
one or more ray samples for a specific wheel.

Wheel keys support three formats:

- `"1"`: wheel at index 1.
- `"1_Idler"`: wheel at index 1, verifying that its name suffix is `Idler`.
- `"Idler"`: find every wheel with that name suffix. Blacklists exclude all
  matches, and overrides apply to all matches.

Each sample's `Offset` is added to the wheel's world position, so the ray
origin does not rotate with the wheel. `Direction` is expressed in wheel-local
space, but its orientation is resolved through the wheel's `HingeConstraint`
reference attachment so wheel spin does not rotate the ray. The hinge's other
attachment must be on the chassis. Direction defaults to local `-Vector3.yAxis`.
The global `GroundCheckDistance` controls ray length.
Each sample's optional `GroundOffset` controls tread clearance from that sample's hit position. If omitted, it defaults to zero.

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
