local GameConfig = {
	Grid = {
		Width = 13,
		Height = 11,
		CellSize = 4,
		Origin = Vector3.new(0, 0, 0),
		WallHeight = 4,
		SoftBlockFillChance = 0.72,
	},

	Camera = {
		Height = 60,
	},

	Round = {
		CountdownSeconds = 3,
		LoadingLeadSeconds = 2,
		MinimumLoadingSeconds = 0.25,
		SpawnTimeoutSeconds = 3,
		DurationSeconds = 180,
		ResultDelaySeconds = 5,
	},

	Player = {
		DefaultMaxBombs = 1,
		DefaultFirePower = 2,
		DefaultWalkSpeed = 16,
		MaxPlayers = 4,
	},

	Lobby = {
		MinimumPlayers = 2,
	},

	Bomb = {
		FuseSeconds = 3,
		FireLifetimeSeconds = 0.5,
		ChainDetonationDelaySeconds = 0.15,
		FireWidthScale = 0.45,
	},

	Powerups = {
		BombCount = 10,
		FireCount = 10,
		PickupBoundsScale = 0.42,
	},

	Curses = {
		HiddenCount = 8,
		PickupBoundsScale = 0.42,
		DurationSeconds = 15,
		InfectionCooldownSeconds = 0.5,
		TurboSpeedMultiplier = 4,
		SlowSpeedMultiplier = 0.25,
		DiarrheaBombIntervalSeconds = 0.6,
	},

	Monsters = {
		BlueCloudCount = 2,
		YellowPerMissingPlayer = 2,
		MinimumSpawnDistanceFromPlayers = 2,
		YellowMoveIntervalSeconds = 1.3,
		BlueMoveIntervalSeconds = 0.675,
		YellowRandomTurnChance = 0.2,
		BlueRandomTurnChance = 0.65,
		HitboxScale = 0.62,
	},

	Match = {
		CupsToWin = 15,
	},
}

return table.freeze(GameConfig)
