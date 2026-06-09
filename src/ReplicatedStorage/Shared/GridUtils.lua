local GameConfig = require(script.Parent.GameConfig)

local GridUtils = {}

GridUtils.Directions = table.freeze({
	Up = Vector2.new(0, -1),
	Down = Vector2.new(0, 1),
	Left = Vector2.new(-1, 0),
	Right = Vector2.new(1, 0),
})

function GridUtils.IsInsideGrid(x: number, y: number): boolean
	return x >= 1
		and x <= GameConfig.Grid.Width
		and y >= 1
		and y <= GameConfig.Grid.Height
end

function GridUtils.ToKey(x: number, y: number): string
	return `{x}:{y}`
end

function GridUtils.FromKey(key: string): (number, number)
	local separator = string.find(key, ":", 1, true)
	assert(separator ~= nil, `Invalid grid key: {key}`)

	local x = tonumber(string.sub(key, 1, separator - 1))
	local y = tonumber(string.sub(key, separator + 1))
	assert(x ~= nil and y ~= nil, `Invalid grid key: {key}`)

	return x, y
end

function GridUtils.GridToWorld(x: number, y: number): Vector3
	local cellSize = GameConfig.Grid.CellSize
	local halfWidth = (GameConfig.Grid.Width - 1) * cellSize / 2
	local halfHeight = (GameConfig.Grid.Height - 1) * cellSize / 2

	return GameConfig.Grid.Origin + Vector3.new(
		(x - 1) * cellSize - halfWidth,
		0,
		(y - 1) * cellSize - halfHeight
	)
end

function GridUtils.WorldToGrid(position: Vector3): (number, number)
	local cellSize = GameConfig.Grid.CellSize
	local halfWidth = (GameConfig.Grid.Width - 1) * cellSize / 2
	local halfHeight = (GameConfig.Grid.Height - 1) * cellSize / 2
	local relative = position - GameConfig.Grid.Origin

	local x = math.floor((relative.X + halfWidth) / cellSize + 0.5) + 1
	local y = math.floor((relative.Z + halfHeight) / cellSize + 0.5) + 1

	return x, y
end

function GridUtils.GetNeighbor(x: number, y: number, direction: Vector2): (number, number)
	return x + direction.X, y + direction.Y
end

return table.freeze(GridUtils)
