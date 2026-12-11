export type TrackSettings = {
	TrackModel: (Model | BasePart)?,
	TrackLength: number,
	LowDetailPartWidth: number,
	LowDetailPartHeight: number,
	MiddleTrack: (Model | BasePart)?,
}

export type TrackTreadData = {
	Instance: Instance,
	Root: BasePart,
	VisualParts: { BasePart },

	MiddleInstance: Instance?,
	MiddleRoot: BasePart?,
	MiddleVisualParts: { BasePart }?,
}

export type TrackVariables = {
	Offset: number,
	Wheels: { BasePart },
	WheelTypes: { boolean },
	Treads: { TrackTreadData },
	LODParts: { BasePart },
	MainPart: BasePart?,
	LodActivated: boolean,
}

export type TrackData = {
	ID: number,

	IsActive: boolean,
	Speed: number,
	LODDistance: number,

	TrackSettings: TrackSettings,
	TrackFolder: Folder?,

	Variables: TrackVariables,

	_ActiveIndex: number?,
}

export type TrackUpdateData = {
	ID: number,
	Speed: number?,
	LODDistance: number?,
	IsActive: boolean?,
}

return {}
