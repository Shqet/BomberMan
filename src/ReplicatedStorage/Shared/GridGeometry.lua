local GameConfig = require(script.Parent.GameConfig)
local GridUtils = require(script.Parent.GridUtils)

local GridGeometry = {}

function GridGeometry.BoundsOverlap(left, right): boolean
	return math.min(left.maxX, right.maxX) > math.max(left.minX, right.minX)
		and math.min(left.maxZ, right.maxZ) > math.max(left.minZ, right.minZ)
end

function GridGeometry.PointInBounds(position: Vector3, bounds): boolean
	return position.X >= bounds.minX
		and position.X <= bounds.maxX
		and position.Z >= bounds.minZ
		and position.Z <= bounds.maxZ
end

function GridGeometry.GetCharacterBounds(character: Model)
	local pivot, size = character:GetBoundingBox()
	local halfSize = size / 2

	return {
		minX = pivot.Position.X - halfSize.X,
		maxX = pivot.Position.X + halfSize.X,
		minZ = pivot.Position.Z - halfSize.Z,
		maxZ = pivot.Position.Z + halfSize.Z,
		center = pivot.Position,
	}
end

function GridGeometry.GetPlayerBounds(player: Player)
	local character = player.Character
	if not character then
		return nil
	end

	return GridGeometry.GetCharacterBounds(character)
end

function GridGeometry.GetCellBounds(x: number, y: number, widthScale: number?)
	local cellSize = GameConfig.Grid.CellSize
	local halfWidth = cellSize * (widthScale or 1) / 2
	local center = GridUtils.GridToWorld(x, y)

	return {
		minX = center.X - halfWidth,
		maxX = center.X + halfWidth,
		minZ = center.Z - halfWidth,
		maxZ = center.Z + halfWidth,
		center = center,
	}
end

function GridGeometry.GetFireBounds(x: number, y: number)
	return GridGeometry.GetCellBounds(x, y, GameConfig.Bomb.FireWidthScale)
end

function GridGeometry.BoundsOverlapGridCell(bounds, x: number, y: number): boolean
	return GridGeometry.BoundsOverlap(bounds, GridGeometry.GetCellBounds(x, y))
end

function GridGeometry.GetDominantGridCellFromBounds(bounds): (number, number)
	local centerX, centerY = GridUtils.WorldToGrid(bounds.center)
	local bestX = centerX
	local bestY = centerY
	local bestArea = -math.huge

	for y = centerY - 1, centerY + 1 do
		for x = centerX - 1, centerX + 1 do
			if GridUtils.IsInsideGrid(x, y) then
				local cellBounds = GridGeometry.GetCellBounds(x, y)
				local overlapX = math.max(0, math.min(bounds.maxX, cellBounds.maxX) - math.max(bounds.minX, cellBounds.minX))
				local overlapZ = math.max(0, math.min(bounds.maxZ, cellBounds.maxZ) - math.max(bounds.minZ, cellBounds.minZ))
				local area = overlapX * overlapZ

				if area > bestArea then
					bestArea = area
					bestX = x
					bestY = y
				end
			end
		end
	end

	return bestX, bestY
end

function GridGeometry.GetPlayerDominantGridCell(player: Player): (number?, number?)
	local bounds = GridGeometry.GetPlayerBounds(player)
	if not bounds then
		return nil, nil
	end

	return GridGeometry.GetDominantGridCellFromBounds(bounds)
end

return table.freeze(GridGeometry)
