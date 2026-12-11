# RbxTrackSystem2

A client-side tank track renderer using a shared serial simulation.

## Quick start

\`\`\`lua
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
\`\`\`

All functions are module-level. Use dot syntax, not colon syntax.

---

## API

### 1. Runtime

#### \`TrackRenderer.Init()\`

\`\`\`lua
TrackRenderer.Init()
\`\`\`

Initializes the shared renderer on the client. Call it before creating tracks. Repeated calls are safe and do not create additional update connections.

### 2. TrackSettings

#### \`TrackRenderer.NewSettings() -> TrackSettings\`

\`\`\`lua
local settings = TrackRenderer.NewSettings()
\`\`\`

Returns a new settings table.

| Property | Type | Default | Description |
|---|---|---:|---|
| \`TrackModel\` | \`Model \| BasePart?\` | \`nil\` | Detailed tread template. Required. |
| \`TrackLength\` | \`number\` | \`100\` | Target length of each detailed tread segment, in studs. |
| \`LowDetailPartWidth\` | \`number\` | \`1\` | Width of generated low-detail parts. |
| \`LowDetailPartHeight\` | \`number\` | \`1\` | Height of generated low-detail parts. |
| \`MiddleTrack\` | \`Model \| BasePart?\` | \`nil\` | Optional template for the additional middle tread segment. |

A template can be a \`BasePart\` or a \`Model\`. Models must contain a \`BasePart\` named \`Main\`; that part is used as the movement root. Connect the model's other parts to it.

Configure settings before calling \`new()\`.

### 3. Creating a track

#### \`TrackRenderer.new(trackSettings, wheels) -> TrackData\`

\`\`\`lua
local track = TrackRenderer.new(settings, tank:GetChildren())
\`\`\`

| Parameter | Type | Description |
|---|---|---|
| \`trackSettings\` | \`TrackSettings\` | Settings returned by \`NewSettings()\`. |
| \`wheels\` | \`{ Instance }\` | Chassis and wheel parts used to build the track path. Non-\`BasePart\` instances are ignored. |

The returned track is initially inactive and receives a unique \`ID\`.

**Wheel naming**

The wheel collection must include a \`BasePart\` named \`Main\` and at least two indexed wheel parts.

\`\`\`text
Main
1_Idler
2_RoadWheel
3_RoadWheel
4_Drive
\`\`\`

Numeric prefixes determine wheel order. Indices must start at \`1\`, be sequential, and contain no duplicates.

### 4. TrackData

\`new()\` returns a plain data table. These are the runtime properties intended for use by game code:

| Property | Type | Default | Description |
|---|---|---:|---|
| \`ID\` | \`number\` | Assigned | Unique track identifier. |
| \`IsActive\` | \`boolean\` | \`false\` | Whether the track is being rendered and updated. |
| \`Speed\` | \`number\` | \`0\` | Track movement speed, in studs per second. |
| \`LODDistance\` | \`number\` | \`100\` | Camera distance from the chassis \`Main\` part at which low detail is used. |

Use \`UpdateData()\` to change runtime properties. Do not assign to \`IsActive\` directly.

### 5. Updating a track

#### \`TrackRenderer.UpdateData(data) -> boolean\`

\`\`\`lua
TrackRenderer.UpdateData({
    ID = track.ID,
    Speed = 0.1,
    LODDistance = 150,
    IsActive = true,
})
\`\`\`

Applies a partial update. Omitted fields remain unchanged.

| Field | Type | Description |
|---|---|---|
| \`ID\` | \`number\` | Required track identifier. |
| \`Speed\` | \`number?\` | New movement speed, in studs per second. |
| \`LODDistance\` | \`number?\` | New low-detail distance threshold, in studs. |
| \`IsActive\` | \`boolean?\` | Starts or stops rendering the track. |

Returns \`true\` when the track exists, or \`false\` when the ID is unknown. Setting \`IsActive = false\` stops rendering without destroying the track.

### 6. Destroying a track

#### \`TrackRenderer.Destroy(trackDataOrID) -> boolean\`

\`\`\`lua
TrackRenderer.Destroy(track)
-- or
TrackRenderer.Destroy(track.ID)
\`\`\`

Destroys the generated track instances and unregisters the track. Accepts the returned \`TrackData\` table or its numeric ID.

Returns \`true\` when the track was destroyed, or \`false\` when it was not found.

---

## Level of detail

- Detailed treads are used within \`LODDistance\`.
- Low-detail parts are used beyond \`LODDistance\`.
- Roblox's lowest saved graphics quality level forces low detail.
- \`LowDetailPartWidth\` and \`LowDetailPartHeight\` control the generated low-detail part dimensions.

## Notes

- The renderer is client-side; initialize and manage it from a \`LocalScript\`.
- Multiple tracks share one \`RenderStepped\` connection and one \`BulkMoveTo()\` update.
- Track records are data tables, not objects with per-track methods.
- The old \`SeparateActor\` setting and per-track Actor mode are not part of this API.
