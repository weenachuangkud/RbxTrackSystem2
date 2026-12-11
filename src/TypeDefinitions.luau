export type TrackSettings = {
	TrackModel: (Model | BasePart)?,
	TrackLength: number,
	LowDetailPartWidth: number,
	LowDetailPartHeight: number,
	MiddleTrack: (Model | BasePart)?,
}

export type TrackData = {
	ID: number,
	IsActive: boolean,
	Speed: number,
	LODDistance: number,
	TrackSettings: TrackSettings,
	TrackFolder: Folder?,
	Variables: any,
	_ActiveIndex: number?,
}

return {}
