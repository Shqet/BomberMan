local GameConfig = {
	Grid = {
		Width = 13,
		Height = 9,
		CellSize = 8,
		Origin = Vector3.new(0, 0, 0),
		WallHeight = 8,
	},

	Camera = {
		Height = 95,
	},

	Round = {
		CountdownSeconds = 3,
		DurationSeconds = 180,
		ResultDelaySeconds = 5,
	},

	Player = {
		DefaultMaxBombs = 1,
		DefaultFirePower = 2,
		MaxPlayers = 4,
	},

	Bomb = {
		FuseSeconds = 3,
		FireLifetimeSeconds = 0.5,
		ChainDetonationDelaySeconds = 0.15,
	},

	Powerups = {
		BombCount = 10,
		FireCount = 10,
	},

	Curses = {
		DurationSeconds = 15,
		InfectionCooldownSeconds = 0.5,
	},

	Match = {
		CupsToWin = 15,
	},
}

return table.freeze(GameConfig)
