# API Reference

All functions are module-level. Call them with dot syntax.

## Runtime

### `TrackRenderer.Init()`

Initializes the client-side simulation. Call it before creating tracks. Repeated calls are safe.

```lua
TrackRenderer.Init()
```

## TrackSettings

### `TrackRenderer.NewSettings() -> TrackSettings`

Returns a new settings table.

```lua
local settings = TrackRenderer.NewSettings()
settings.TrackModel = ReplicatedStorage.Tracks.SimpleTrack
settings.TrackLength = 0.65
```

| Property | Type | Default | Description |
|---|---|---:|---|
| `TrackModel` | `(Model \| BasePart)?` | `nil` | Detailed tread template. Required before creating a track. |
| `TrackLength` | `number` | `100` | Target length of each detailed tread segment, in studs. |
| `LowDetailPartWidth` | `number` | `1` | Width of generated low-detail parts. |
| `LowDetailPartHeight` | `number` | `1` | Height of generated low-detail parts. |
| `MiddleTrack` | `(Model \| BasePart)?` | `nil` | Optional additional tread template. |

A template can be a `BasePart` or a `Model`. A model must contain a `BasePart` named `Main`; connect its other parts to that root. The same requirement applies to `MiddleTrack`.

## Creating a track

### `TrackRenderer.new(trackSettings: TrackSettings, wheels: {Instance}) -> TrackData`

Creates a track and returns its data table. New tracks are inactive.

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

## TrackData

`new()` returns a plain table. Use these properties to identify and control the track.

| Property | Type | Default | Description |
|---|---|---:|---|
| `ID` | `number` | Assigned | Unique track identifier. |
| `IsActive` | `boolean` | `false` | Whether the track is being rendered. |
| `Speed` | `number` | `0` | Track movement speed, in studs per second. |
| `LODDistance` | `number` | `100` | Camera distance from the chassis `Main` part before low detail is used. |

Use `UpdateData()` to change runtime properties.

## Updating a track

### `TrackRenderer.UpdateData(data: TrackUpdateData) -> boolean`

Updates one or more properties. Omitted fields remain unchanged.

```lua
TrackRenderer.UpdateData({
    ID = track.ID,
    Speed = 0.1,
    LODDistance = 150,
    IsActive = true,
})
```

| Field | Type | Description |
|---|---|---|
| `ID` | `number` | Required track identifier. |
| `Speed` | `number?` | New movement speed, in studs per second. |
| `LODDistance` | `number?` | New low-detail distance threshold, in studs. |
| `IsActive` | `boolean?` | Starts or stops rendering the track. |

Returns `true` if the track exists, otherwise `false`. Setting `IsActive = false` stops rendering but keeps the track registered.

## Destroying a track

### `TrackRenderer.Destroy(trackDataOrID: TrackData | number) -> boolean`

Destroys the generated instances and unregisters the track. Pass either the track table or its ID.

```lua
TrackRenderer.Destroy(track)
-- or
TrackRenderer.Destroy(track.ID)
```

Returns `true` if the track was destroyed, otherwise `false`.

## Level of detail

- Detailed treads are used while the camera is within `LODDistance` of the chassis `Main` part.
- Generated low-detail parts are used beyond that distance.
- Roblox's lowest saved graphics quality level forces low detail.
- `LowDetailPartWidth` and `LowDetailPartHeight` control the generated low-detail part dimensions.
