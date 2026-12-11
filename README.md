# RbxTrackSystem2

A data-oriented fork of [CornerYes/TrackSystem](https://github.com/CornerYes/TrackSystem).

## Usage

Initialize the renderer once on the client. Any LocalScript in the same client execution context can then create tracks through the shared ModuleScript.

```lua
local TrackRenderer = require(path.to.TrackRenderer)

TrackRenderer.Init()

local track = TrackRenderer.new(settings, wheels)

TrackRenderer.UpdateData({
    ID = track.ID,
    Speed = 20,
    IsActive = true,
})

TrackRenderer.UpdateData({
    ID = track.ID,
    LODDistance = 150,
})

TrackRenderer.Destroy(track.ID)
```

## Architecture

- `Init()` creates one shared serial update connection.
- `new()` creates a plain track-data table and registers it by `ID`.
- `UpdateData()` applies partial updates to a registered track.
- Only active tracks are processed by the update loop.
- Tread and middle-tread movement is collected into shared buffers and applied with one `BulkMoveTo()` call per frame.
- `Destroy()` unregisters the track and destroys its generated instances.

This version uses the serial AoS simulation architecture. The legacy per-track Actor mode is not part of this API.
