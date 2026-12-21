export type InitSettings = {
	SimulationMode: ("Serial" | "Parallel")?,
	WorkerCount: number?,
}

export type GroundCheckSample = {
	Offset: Vector3?,
	Direction: Vector3?,
}

export type GroundCheckWheel = {
	Index: number,
	Wheel: BasePart,
	Samples: { GroundCheckSample }?,
}

export type TrackSettings = {
	TrackModel: (Model | BasePart)?,
	TrackLength: number,
	TrackOffset: number?,
	GroundCheck: boolean?,
	GroundCheckDistance: number?,
	GroundCheckBlacklist: { string }?,
	GroundCheckOverrides: { [string]: { GroundCheckSample } }?,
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
	GroundCheckParams: RaycastParams?,
	GroundCheckWheels: { GroundCheckWheel },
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
	GroundCheckBlacklist: { string }?,
	GroundCheckOverrides: { [string]: { GroundCheckSample } }?,
}

return {}
