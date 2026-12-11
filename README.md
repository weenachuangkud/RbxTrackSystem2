# RbxTrackSystem2

A data-oriented fork of [CornerYes/TrackSystem](https://github.com/CornerYes/TrackSystem).

RbxTrackSystem2 renders tank tracks on the client. Its public API uses one shared renderer runtime, while each created track is represented by a data table.

## Quick start

Require the same ModuleScript from your client scripts and initialize the renderer once. Create as many track records as you need after initialization.

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TrackRenderer = require(ReplicatedStorage.Modules.TrackRenderer)

-- Initialize the shared client runtime once.
TrackRenderer.Init()

local settings = TrackRenderer.NewSettings()
settings.TrackModel = ReplicatedStorage.Tracks.SimpleTrack
settings.TrackLength = 0.65
settings.LowDetailPartWidth = 3
settings.LowDetailPartHeight = 0.3

local track = TrackRenderer.new(settings, workspace.Tank:GetChildren())

-- Tracks are created inactive. Activate one and set its speed.
TrackRenderer.UpdateData({
    ID = track.ID,
    Speed = 0.05,
    IsActive = true,
})

-- Change only the speed.
TrackRenderer.UpdateData({
    ID = track.ID,
    Speed = 0.1,
})

-- Stop rendering this track without destroying it.
TrackRenderer.UpdateData({
    ID = track.ID,
    IsActive = false,
})

-- Destroy the track and its generated instances.
TrackRenderer.Destroy(track)
```

All public functions are module-level functions. Call them with dot syntax, not colon syntax.

---

## API

### TrackRenderer.Init()

`lua
TrackRenderer.Init()
`

Initializes the shared renderer runtime on the client.

- Must be called before TrackRenderer.new().
- Creates the shared RenderStepped update connection.
- Creates or reuses workspace.Terrain.Tracks for generated track instances.
- Safe to call more than once; repeated calls do not create additional update connections.
- Must run in a client context. Calling it on the server raises an error.

There is no per-track Render() method and no separate update connection for each track. The renderer updates every active track through the shared runtime.

### TrackRenderer.NewSettings()

`lua
local settings = TrackRenderer.NewSettings()
`

Returns a new settings table with these defaults.

| Property | Type | Default | Description |
|---|---|---:|---|
| TrackModel | Model or BasePart, optional | nil | Template used to create each detailed tread segment. Required before calling new(). |
| TrackLength | number | 100 | Target length of each detailed tread segment, in studs. Must be greater than zero. |
| LowDetailPartWidth | number | 1 | Width of the generated low-detail track parts, in studs. |
| LowDetailPartHeight | number | 1 | Height of the generated low-detail track parts, in studs. |
| MiddleTrack | Model or BasePart, optional | nil | Optional template for an additional tread segment placed between regular detailed segments. |

The returned table can be modified before passing it to TrackRenderer.new():

`lua
local settings = TrackRenderer.NewSettings()

settings.TrackModel = ReplicatedStorage.Tracks.SimpleTrack
settings.TrackLength = 0.65
settings.LowDetailPartWidth = 3
settings.LowDetailPartHeight = 0.3
settings.MiddleTrack = ReplicatedStorage.Tracks.MiddleTrack
`

TrackModel is required. A template can be a single BasePart or a Model. If it is a Model, it must contain a BasePart named Main somewhere inside it. The same rule applies to MiddleTrack when it is a Model.

The renderer moves the template's Main part (or the BasePart itself). Other visual parts in a model must be connected to that root part so they follow its movement.

Treat settings as creation-time configuration. Set them before calling new().

### TrackRenderer.new(trackSettings, wheels)

`lua
local track = TrackRenderer.new(settings, wheels)
`

Creates a track, generates its detailed and low-detail instances, registers it with the shared runtime, and returns a TrackData table.

| Parameter | Type | Description |
|---|---|---|
| trackSettings | TrackSettings | Settings returned by NewSettings() and configured before creation. |
| wheels | { Instance } | Collection containing the chassis Main part and the indexed wheel parts. Non-BasePart instances are ignored. |

The track is initially inactive. Call UpdateData() with IsActive = true to start rendering and movement.

Each created track receives a unique numeric ID. Use this ID with UpdateData(), or pass either the ID or the returned track table to Destroy().

#### Wheel naming

The wheel collection must contain:

- A BasePart named exactly Main. This is the chassis reference used for low-detail track welding and distance checks.
- At least two indexed wheel BaseParts. Each wheel name must start with a positive, sequential index.

Examples:

`text
Main
1_Idler
2_RoadWheel
3_RoadWheel
4_Drive
`

The numeric prefixes determine wheel order; the order of instances in the wheels array does not. Indices must start at 1 and have no gaps or duplicates. The suffix after "_" is used as a wheel-type marker by the path builder; the suffix text itself is not interpreted.

### TrackData

new() returns a plain data table. Its main fields are:

| Property | Type | Default | Description |
|---|---|---:|---|
| ID | number | Assigned | Unique ID assigned by the renderer. Use it to identify this track in UpdateData(). |
| IsActive | boolean | false | Whether this track is registered in the active update list and rendered. Change it through UpdateData(). |
| Speed | number | 0 | Track movement speed in studs per second. Positive and negative values move along the track path in opposite directions. |
| LODDistance | number | 100 | Camera distance from the chassis Main part, in studs, beyond which the low-detail track is shown. |
| TrackSettings | TrackSettings | Provided settings | Settings used to create this track. |
| TrackFolder | Folder, optional | Generated | Folder containing this track's generated instances, under workspace.Terrain.Tracks. Managed by the renderer. |
| Variables | TrackVariables | Generated | Internal cached wheel, tread, LOD, and movement state. Do not modify it directly. |
| _ActiveIndex | number, optional | nil | Internal index in the renderer's active-track array. Do not modify it. |

Use UpdateData() to change runtime properties instead of assigning to the returned table directly. In particular, changing IsActive directly does not update the renderer's active-track list.

#### TrackVariables (internal)

The returned TrackData includes a Variables table used internally by the renderer.

| Property | Type | Description |
|---|---|---|
| Offset | number | Normalized position offset around the track path. |
| Wheels | { BasePart } | Wheel parts ordered by their numeric name prefixes. |
| WheelTypes | { boolean } | Cached wheel-type markers derived from the wheel names. |
| Treads | { TrackTreadData } | Generated detailed tread instances and their cached root/visual parts. |
| LODParts | { BasePart } | Generated low-detail parts. |
| MainPart | BasePart, optional | The chassis part named Main. |
| LodActivated | boolean | Whether the low-detail representation is currently selected. |

These fields are exposed as part of the data record, but they are renderer-owned implementation state. Do not edit or depend on them in game code.

### TrackRenderer.UpdateData(data)

`lua
local success = TrackRenderer.UpdateData({
    ID = track.ID,
    Speed = 0.15,
    LODDistance = 150,
    IsActive = true,
})
`

Applies a partial update to an existing track. Only fields supplied in the table are changed.

| Field | Type | Required | Description |
|---|---|---|---|
| ID | number | Yes | ID of the track to update. |
| Speed | number, optional | No | New movement speed, in studs per second. |
| LODDistance | number, optional | No | New distance threshold for low-detail rendering, in studs. |
| IsActive | boolean, optional | No | Activates or deactivates the track. |

You can update any combination of optional fields in one call:

`lua
-- Change speed only.
TrackRenderer.UpdateData({
    ID = track.ID,
    Speed = 0.2,
})

-- Change LOD distance and active state.
TrackRenderer.UpdateData({
    ID = track.ID,
    LODDistance = 75,
    IsActive = true,
})
`

Returns true when the ID belongs to a registered track. Returns false when the ID is unknown or the track has already been destroyed. Invalid field types raise an error.

Setting IsActive to false removes the track from the active update list and hides its generated visuals. The track remains registered and can be activated again later.

### TrackRenderer.Destroy(trackDataOrID)

`lua
TrackRenderer.Destroy(track)
-- or
TrackRenderer.Destroy(track.ID)
`

Unregisters the track, destroys its generated folder and instances, and clears its cached runtime data.

- Accepts either the TrackData table returned by new() or its numeric ID.
- Returns true when a registered track was destroyed.
- Returns false when the track ID is not registered.
- A destroyed track cannot be reactivated. Call new() to create another one.

---

## Level of detail

The renderer creates both detailed tread instances and a low-detail representation when a track is created.

- Detailed tread instances are shown while the track is active and outside the low-detail range.
- Low-detail parts are shown when the camera is farther from the chassis Main part than LODDistance.
- Roblox's lowest saved graphics quality level also forces the low-detail representation.
- LowDetailPartWidth and LowDetailPartHeight control the cross-section of the generated low-detail parts.
- If MiddleTrack is provided, an additional middle segment is created and moved with each detailed tread segment.

LOD visibility is selected by the shared renderer. It is not a per-track rendering mode that needs to be updated manually.

---

## Updating multiple tracks

A single LocalScript can manage many track records. Other LocalScripts that require the same ModuleScript can also use the shared module runtime.

`lua
local TrackRenderer = require(game.ReplicatedStorage.Modules.TrackRenderer)

TrackRenderer.Init()

local tracks = {}

for _, tank in workspace.Tanks:GetChildren() do
    if not tank:IsA("Model") then
        continue
    end

    local settings = TrackRenderer.NewSettings()
    settings.TrackModel = game.ReplicatedStorage.Tracks.SimpleTrack
    settings.TrackLength = 0.65

    local track = TrackRenderer.new(settings, tank:GetChildren())

    TrackRenderer.UpdateData({
        ID = track.ID,
        Speed = 0.05,
        IsActive = true,
    })

    table.insert(tracks, track)
end

-- Change every track's speed.
local function SetAllTrackSpeeds(speed: number)
    for _, track in tracks do
        TrackRenderer.UpdateData({
            ID = track.ID,
            Speed = speed,
        })
    end
end

-- Stop every track without destroying it.
local function StopAllTracks()
    for _, track in tracks do
        TrackRenderer.UpdateData({
            ID = track.ID,
            IsActive = false,
        })
    end
end

-- Destroy every track.
local function DestroyAllTracks()
    for _, track in tracks do
        TrackRenderer.Destroy(track.ID)
    end

    table.clear(tracks)
end
`

## Runtime notes

- The renderer is client-side. Create and update visual tracks from LocalScripts.
- Call Init() before creating tracks. It is safe for multiple LocalScripts to call it because initialization is shared and idempotent.
- Each active track is updated by the same RenderStepped connection.
- Tread movement is collected into shared buffers and applied with workspace:BulkMoveTo() once per frame.
- Track records are plain tables, not objects with per-track methods.
- The old per-track Actor mode and SeparateActor setting are not part of this API.
