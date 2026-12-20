export type InitSettings = {
	SimulationMode: ("Serial" | "Parallel")?,
	WorkerCount: number?,
}

export type TrackSettings = {
	TrackModel: (Model | BasePart)?,
	TrackLength: number,
	TreadMode: ("BulkMoveTo" | "Motor6D")?,
	TrackOffset: number?,
	GroundCheck: boolean?,
	GroundCheckDistance: number?,
	GroundCheckHeight: number?,
	GroundCheckDebug: boolean?,
	GroundOffset: number?,
	LowDetailPartWidth: number,
	LowDetailPartHeight: number,
	MiddleTrack: (Model | BasePart)?,
}

export type TrackHandle = {
	ID: number,
}

export type TrackTreadData = {
	Instance: Instance,
	Root: BasePart,
	VisualParts: { BasePart },
	Motor: Motor6D?,

	MiddleInstance: Instance?,
	MiddleRoot: BasePart?,
	MiddleVisualParts: { BasePart }?,
	MiddleMotor: Motor6D?,
}

export type TrackVariables = {
	Offset: number,
	Wheels: { BasePart },
	WheelTypes: { boolean },
	Treads: { TrackTreadData },
	LODParts: { BasePart },
	MainPart: BasePart?,
	GroundCheckParams: RaycastParams?,
	LodActivated: boolean,
}

export type TrackData = {
	ID: number,

	IsActive: boolean,
	Speed: number,
	LODDistance: number,
	ForceLOD: boolean,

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
	ForceLOD: boolean?,
	GroundCheckDistance: number?,
	GroundCheckHeight: number?,
}

return {}
