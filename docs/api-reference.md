# API Reference

All functions are module-level. Call them with dot syntax.

## Runtime

### `TrackRenderer.Init(settings: InitSettings?)`

Initializes the selected client-side simulation. The default mode is `"Serial"`.

```lua
-- Serial (default)
TrackRenderer.Init()

-- Parallel
TrackRenderer.Init({
    SimulationMode = "Parallel",
    WorkerCount = 4,
})
```

| Setting | Type | Default | Description |
|---|---|---:|---|
| `SimulationMode` | `"Serial" \| "Parallel"` | `"Serial"` | Selects the simulation implementation. |
| `WorkerCount` | `number?` | `4` | Number of Actor workers in Parallel mode. Must be a positive integer. |

The simulation mode cannot be changed while initialized. Call `TrackRenderer.Deinit()` before switching modes. Calling `Init()` again with no settings, or with the same mode, is safe.

### `TrackRenderer.Deinit()`

Stops the simulation, destroys all generated track instances, and releases the worker pool in Parallel mode. You can call `Init()` again afterward with either simulation mode.

## TrackSettings

### `TrackRenderer.NewSettings() -> TrackSettings`

Returns a new settings table.

```lua
local settings = TrackRenderer.NewSettings()
settings.TrackModel = ReplicatedStorage.Tracks.SimpleTrack
settings.TrackLength = 1.21
settings.TrackOffset = 0.1
settings.GroundCheck = true
settings.GroundCheckDistance = 5
settings.GroundCheckBlacklist = { "1_Idler" }
settings.GroundCheckOverrides = {
    ["2_RoadWheel"] = {
        { Offset = Vector3.zero, Direction = -Vector3.yAxis },
        { Offset = Vector3.new(0, -0.5, 0), Direction = Vector3.yAxis },
    },
}
settings.GroundCheckDebug = true
```

| Property | Type | Default | Description |
|---|---|---:|---|
| `TrackModel` | `(Model \| BasePart)?` | `nil` | Detailed tread template. Required before creating a track. |
| `TrackLength` | `number` | `100` | Target distance between adjacent tread centers, in studs. Set it close to the tread model's `Main.Size.Z` (for example, `1.21`). The final spacing can be slightly smaller so the loop closes without gaps. |
| `TrackOffset` | `number?` | `0` | Moves the track path away from or toward the wheel centers, in studs. Positive values move outward; negative values move inward. |
| `GroundCheck` | `boolean?` | `false` | Checks every wheel by default and applies ground correction to nearby straight path sections. Wheel arcs remain defined by wheel geometry. |
| `GroundCheckDistance` | `number?` | `5` | Ray length for each configured wheel sample, in studs. |
| `GroundCheckDebug` | `boolean?` | `false` | Draws the ground-check ray. Orange marks the origin, green indicates a hit, and red indicates a miss. |
| `LowDetailPartWidth` | `number` | `1` | Width of generated low-detail parts. |
| `LowDetailPartHeight` | `number` | `1` | Height of generated low-detail parts. |
| `MiddleTrack` | `(Model \| BasePart)?` | `nil` | Optional additional tread template. |

A template can be a `BasePart` or a `Model`. A model must contain a `BasePart` named `Main`; connect its other parts to that root. The same requirement applies to `MiddleTrack`.

### Per-wheel ground-check configuration

| Property | Type | Default | Description |
|---|---|---:|---|
| `GroundCheckBlacklist` | `{string}?` | `{}` | Wheel keys to exclude. Every wheel not listed is checked. |
| `GroundCheckOverrides` | `{[string]: {GroundCheckSample}}?` | `{}` | Replaces the default sample list for the selected wheel. Each sample can set a world-space `Offset` and `Direction`, plus an optional `GroundOffset` for tread clearance from that sample's hit position. Positive values move the tread away from the ground; negative values move it toward the ground. Omitted `GroundOffset` defaults to zero. |

Wheel keys accept:

- `"1"` — wheel index 1.
- `"1_Idler"` — wheel index 1, with its `Idler` name suffix verified.
- `"Idler"` — resolve every wheel with that name suffix. In `GroundCheckBlacklist`, all matches are excluded. In `GroundCheckOverrides`, the same sample configuration is applied to all matches.

A name-suffix key can match multiple wheels; the same override sample list is applied to every match. Do not configure the same wheel through multiple override keys. Both `Offset` and `Direction` are world-space values and do not rotate with the wheel. `Direction` defaults to `-Vector3.yAxis`. Multiple samples can be used on one wheel, including rays in opposite directions.

```lua
settings.GroundCheckBlacklist = { "1", "2_Idler" }
settings.GroundCheckOverrides = {
    ["3_RoadWheel"] = {
        { Offset = Vector3.zero, Direction = -Vector3.yAxis },
        { Offset = Vector3.new(0, -0.5, 0), Direction = Vector3.yAxis },
    },
}
```

Ground correction selects the nearest successful sample by ray-origin distance in the horizontal plane. It affects straight path sections only; wheel arcs remain positioned from wheel geometry. Debug mode draws every configured sample ray.

## Creating a track

### `TrackRenderer.new(trackSettings: TrackSettings, wheels: {Instance}) -> TrackHandle`

Creates a track and returns a lightweight handle. New tracks are inactive. In Parallel mode, creation is dispatched to the assigned worker and the generated parts appear asynchronously.

```lua
local track = TrackRenderer.new(settings, tank:GetChildren())
```

| Parameter | Type | Description |
|---|---|---|
| `trackSettings` | `TrackSettings` | Settings returned by `NewSettings()`. |
| `wheels` | `{Instance}` | Chassis and wheel instances. Non-`BasePart` instances are ignored. |

The wheel list must contain the chassis part named `Main` and at least two wheel parts with sequential numeric prefixes:

```text
Main
1_Idler
2_RoadWheel
3_RoadWheel
4_Drive
```

Indices must start at `1`, with no gaps or duplicates.

## TrackHandle

The returned handle is a plain table.

| Property | Type | Description |
|---|---|---|
| `ID` | `number` | Unique track identifier. |

The handle does not expose the worker's internal simulation record. Use `UpdateData()` to change runtime properties.

## Updating a track

### `TrackRenderer.UpdateData(data: TrackUpdateData) -> boolean`

Updates one or more properties. Omitted fields remain unchanged.

```lua
TrackRenderer.UpdateData({
    ID = track.ID,
    Speed = 0.1,
    LODDistance = 150,
    IsActive = true,
    ForceLOD = false,
    GroundCheckDistance = 5,
    GroundCheckBlacklist = { "1_Idler" },
    GroundCheckOverrides = {
        ["2_RoadWheel"] = {
            { Offset = Vector3.zero, Direction = -Vector3.yAxis, GroundOffset = 0.1 },
        },
    },
})
```

| Field | Type | Default | Description |
|---|---|---:|---|
| `ID` | `number` | Required | Track identifier. |
| `Speed` | `number?` | Unchanged | New movement speed, in studs per second. |
| `LODDistance` | `number?` | Unchanged | New low-detail distance threshold, in studs. |
| `IsActive` | `boolean?` | Unchanged | Starts or stops rendering the track. |
| `ForceLOD` | `boolean?` | `false` | Forces low-detail rendering when true; false returns to automatic LOD. |
| `GroundCheckDistance` | `number?` | Unchanged | Changes the maximum downward ground-check ray length for this track at runtime. |
| `GroundCheckBlacklist` | `{string}?` | Unchanged | Replaces the wheel blacklist at runtime; pass `{}` to clear it. |
| `GroundCheckOverrides` | `{[string]: {GroundCheckSample}}?` | Unchanged | Replaces per-wheel samples at runtime; pass `{}` to clear overrides. |

Returns `true` if the track is known to the selected simulation, otherwise `false`. In Parallel mode, the update is dispatched asynchronously to the owning worker.

## Destroying a track

### `TrackRenderer.Destroy(trackHandle: TrackHandle | number) -> boolean`

Destroys the generated instances and unregisters the track. Pass either the track handle or its ID.

```lua
TrackRenderer.Destroy(track)
-- or
TrackRenderer.Destroy(track.ID)
```

Returns `true` if the track was registered, otherwise `false`.

## Level of detail

- Detailed treads are used while the camera is within `LODDistance` of the chassis `Main` part.
- Generated low-detail parts are used beyond that distance.
- `ForceLOD = true` bypasses the distance check and forces low detail.
- Roblox's lowest saved graphics quality level forces low detail.
- `LowDetailPartWidth` and `LowDetailPartHeight` control generated low-detail part dimensions.

## Parallel simulation

Parallel mode creates a fixed pool of Actor workers and assigns each new track to one worker using round-robin assignment. Each worker owns its local track records and active-track array.

The worker pool is created through the bundled VMsDispatcher module. Tracks are assigned to workers in round-robin order, and the public API keeps an ID-to-worker mapping so updates and destruction return to the worker that owns each track.

Each worker keeps its own `TrackByID` registry, dense `ActiveTracks` array, and movement buffers. It calculates tread CFrames in parallel, synchronizes, then applies its own `BulkMoveTo()` batch. Camera position and graphics quality are sent to workers as a small context update. No SharedTables or separate coordinator module are used.

Track creation, updates, and destruction are dispatched asynchronously. The returned boolean from `UpdateData()` confirms that the track ID is registered with a worker and the command was dispatched; it does not confirm that the worker has already applied it.

Parallel mode is experimental and should be profiled against Serial mode in the target experience. More Actors do not automatically mean better performance.
