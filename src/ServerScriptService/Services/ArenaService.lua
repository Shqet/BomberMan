local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CellTypes = require(Shared.CellTypes)
local GameConfig = require(Shared.GameConfig)
local GridUtils = require(Shared.GridUtils)

local ArenaService = {}

ArenaService._grid = {}
ArenaService._spawnCells = {}
ArenaService._arenaFolder = nil
ArenaService._cellPartsByKey = {}

local CELL_COLORS = {
	[CellTypes.Empty] = Color3.fromRGB(44, 137, 70),
	[CellTypes.Spawn] = Color3.fromRGB(72, 175, 92),
	[CellTypes.SolidWall] = Color3.fromRGB(88, 92, 98),
	[CellTypes.SoftBlock] = Color3.fromRGB(155, 98, 54),
	[CellTypes.Bomb] = Color3.fromRGB(20, 20, 24),
	[CellTypes.Powerup] = Color3.fromRGB(245, 204, 76),
	[CellTypes.Curse] = Color3.fromRGB(145, 91, 187),
	[CellTypes.Fire] = Color3.fromRGB(255, 97, 46),
}

local WALKABLE_CELLS = {
	[CellTypes.Empty] = true,
	[CellTypes.Spawn] = true,
	[CellTypes.Powerup] = true,
	[CellTypes.Curse] = true,
	[CellTypes.Fire] = true,
}

local function isInternalPillarCell(x: number, y: number): boolean
	return x % 2 == 0 and y % 2 == 0
end

local function isSpawnSafeCell(x: number, y: number): boolean
	local maxX = GameConfig.Grid.Width
	local maxY = GameConfig.Grid.Height

	return (x == 1 and y == 1)
		or (x == 2 and y == 1)
		or (x == 1 and y == 2)
		or (x == maxX and y == 1)
		or (x == maxX - 1 and y == 1)
		or (x == maxX and y == 2)
		or (x == 1 and y == maxY)
		or (x == 2 and y == maxY)
		or (x == 1 and y == maxY - 1)
		or (x == maxX and y == maxY)
		or (x == maxX - 1 and y == maxY)
		or (x == maxX and y == maxY - 1)
end

local function createCellPart(cell)
	local cellSize = GameConfig.Grid.CellSize
	local part = Instance.new("Part")

	part.Name = `{cell.type}_{cell.x}_{cell.y}`
	part.Anchored = true
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Material = Enum.Material.SmoothPlastic
	part.Color = CELL_COLORS[cell.type] or CELL_COLORS[CellTypes.Empty]
	part.Size = Vector3.new(cellSize, 1, cellSize)
	part.Position = GridUtils.GridToWorld(cell.x, cell.y)
	part:SetAttribute("GridX", cell.x)
	part:SetAttribute("GridY", cell.y)
	part:SetAttribute("CellType", cell.type)

	if cell.type == CellTypes.SolidWall then
		part.Size = Vector3.new(cellSize, cellSize, cellSize)
		part.Position += Vector3.new(0, cellSize / 2 - 0.5, 0)
	elseif cell.type == CellTypes.SoftBlock then
		part.Size = Vector3.new(cellSize * 0.95, cellSize * 0.9, cellSize * 0.95)
		part.Position += Vector3.new(0, cellSize * 0.45 - 0.5, 0)
		part.Transparency = 0.28
	else
		part.Size = Vector3.new(cellSize, 0.3, cellSize)
		part.Position -= Vector3.new(0, 0.35, 0)
	end

	return part
end

local function shouldPlaceSoftBlock(x: number, y: number): boolean
	local seed = x * 73856093 + y * 19349663
	local value = Random.new(seed):NextNumber()

	return value <= GameConfig.Grid.SoftBlockFillChance
end

local function createPerimeterWallPart(x: number, y: number)
	local cellSize = GameConfig.Grid.CellSize
	local wallHeight = GameConfig.Grid.WallHeight
	local part = Instance.new("Part")

	part.Name = `PerimeterWall_{x}_{y}`
	part.Anchored = true
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Material = Enum.Material.SmoothPlastic
	part.Color = CELL_COLORS[CellTypes.SolidWall]
	part.Size = Vector3.new(cellSize, wallHeight, cellSize)
	part.Position = GridUtils.GridToWorld(x, y) + Vector3.new(0, wallHeight / 2 - 0.5, 0)
	part:SetAttribute("GridX", x)
	part:SetAttribute("GridY", y)
	part:SetAttribute("CellType", CellTypes.SolidWall)

	return part
end

function ArenaService:GenerateArena()
	self._grid = {}
	self._cellPartsByKey = {}
	self._spawnCells = {
		{ x = 1, y = 1 },
		{ x = GameConfig.Grid.Width, y = GameConfig.Grid.Height },
		{ x = GameConfig.Grid.Width, y = 1 },
		{ x = 1, y = GameConfig.Grid.Height },
	}

	for y = 1, GameConfig.Grid.Height do
		for x = 1, GameConfig.Grid.Width do
			local cellType = CellTypes.Empty

			if isInternalPillarCell(x, y) then
				cellType = CellTypes.SolidWall
			end

			if isSpawnSafeCell(x, y) then
				cellType = CellTypes.Empty
			end

			if cellType == CellTypes.Empty and shouldPlaceSoftBlock(x, y) then
				cellType = CellTypes.SoftBlock
			end

			if isSpawnSafeCell(x, y) then
				cellType = CellTypes.Empty
			end

			self._grid[GridUtils.ToKey(x, y)] = {
				x = x,
				y = y,
				type = cellType,
				hiddenItem = nil,
			}
		end
	end

	for spawnIndex, spawnCell in ipairs(self._spawnCells) do
		local cell = self:GetCell(spawnCell.x, spawnCell.y)
		cell.type = CellTypes.Spawn
		cell.spawnIndex = spawnIndex
	end

	return self._grid
end

function ArenaService:BuildArena()
	if not next(self._grid) then
		self:GenerateArena()
	end

	if self._arenaFolder then
		self._arenaFolder:Destroy()
	end
	self._cellPartsByKey = {}

	local arenaFolder = Instance.new("Folder")
	arenaFolder.Name = "Arena"
	arenaFolder.Parent = Workspace
	self._arenaFolder = arenaFolder

	for _, cell in pairs(self._grid) do
		self:_buildCellPart(cell)
	end

	self:_buildPerimeterWalls(arenaFolder)

	return arenaFolder
end

function ArenaService:_buildCellPart(cell)
	local key = GridUtils.ToKey(cell.x, cell.y)
	local existingPart = self._cellPartsByKey[key]
	if existingPart then
		existingPart:Destroy()
	end

	local part = createCellPart(cell)
	part.Parent = self._arenaFolder
	self._cellPartsByKey[key] = part

	return part
end

function ArenaService:_buildPerimeterWalls(arenaFolder)
	for x = 0, GameConfig.Grid.Width + 1 do
		createPerimeterWallPart(x, 0).Parent = arenaFolder
		createPerimeterWallPart(x, GameConfig.Grid.Height + 1).Parent = arenaFolder
	end

	for y = 1, GameConfig.Grid.Height do
		createPerimeterWallPart(0, y).Parent = arenaFolder
		createPerimeterWallPart(GameConfig.Grid.Width + 1, y).Parent = arenaFolder
	end
end

function ArenaService:GetCell(x: number, y: number)
	if not GridUtils.IsInsideGrid(x, y) then
		return nil
	end

	return self._grid[GridUtils.ToKey(x, y)]
end

function ArenaService:SetCellType(x: number, y: number, cellType: string, updateVisual: boolean?)
	local cell = self:GetCell(x, y)
	assert(cell ~= nil, `Cell is outside the grid: {x}, {y}`)

	cell.type = cellType
	if updateVisual ~= false and self._arenaFolder then
		self:_buildCellPart(cell)
	end

	return cell
end

function ArenaService:IsInsideGrid(x: number, y: number): boolean
	return GridUtils.IsInsideGrid(x, y)
end

function ArenaService:GetCellWorldCFrame(x: number, y: number): CFrame
	return CFrame.new(GridUtils.GridToWorld(x, y))
end

function ArenaService:IsWalkable(x: number, y: number, _player: Player?): boolean
	local cell = self:GetCell(x, y)
	if not cell then
		return false
	end

	return WALKABLE_CELLS[cell.type] == true
end

function ArenaService:GetSpawnCells()
	return table.clone(self._spawnCells)
end

function ArenaService:GetCellsByType(cellType: string)
	local cells = {}

	for _, cell in pairs(self._grid) do
		if cell.type == cellType then
			table.insert(cells, cell)
		end
	end

	table.sort(cells, function(left, right)
		if left.y == right.y then
			return left.x < right.x
		end

		return left.y < right.y
	end)

	return cells
end

function ArenaService:Start()
	self:GenerateArena()
	self:BuildArena()
end

return ArenaService
