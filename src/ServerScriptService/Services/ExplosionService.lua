local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CellTypes = require(Shared.CellTypes)
local GameConfig = require(Shared.GameConfig)
local GridUtils = require(Shared.GridUtils)

local ExplosionService = {}

ExplosionService._arenaService = nil
ExplosionService._playerStateService = nil
ExplosionService._roundService = nil
ExplosionService._bombService = nil
ExplosionService._powerupService = nil
ExplosionService._curseService = nil
ExplosionService._fireFolder = nil
ExplosionService._fireGeneration = 0

local BLOCKING_CELL_TYPES = {
	[CellTypes.SolidWall] = true,
	[CellTypes.SoftBlock] = true,
	[CellTypes.Powerup] = true,
	[CellTypes.Curse] = true,
	[CellTypes.Bomb] = true,
}

local DESTROYED_BY_FIRE = {
	[CellTypes.SoftBlock] = true,
	[CellTypes.Powerup] = true,
	[CellTypes.Curse] = true,
}

local function getFireBounds(x: number, y: number)
	local cellSize = GameConfig.Grid.CellSize
	local halfWidth = cellSize * GameConfig.Bomb.FireWidthScale / 2
	local center = GridUtils.GridToWorld(x, y)

	return {
		minX = center.X - halfWidth,
		maxX = center.X + halfWidth,
		minZ = center.Z - halfWidth,
		maxZ = center.Z + halfWidth,
	}
end

local function pointInBounds(position: Vector3, bounds): boolean
	return position.X >= bounds.minX
		and position.X <= bounds.maxX
		and position.Z >= bounds.minZ
		and position.Z <= bounds.maxZ
end

local function getCharacterRoot(player: Player): BasePart?
	local character = player.Character
	if not character then
		return nil
	end

	local rootPart = character:FindFirstChild("HumanoidRootPart")
	if rootPart and rootPart:IsA("BasePart") then
		return rootPart
	end

	return nil
end

local function killCharacter(player: Player)
	local character = player.Character
	if not character then
		return
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Health = 0
	end
end

local function createFirePart(x: number, y: number)
	local cellSize = GameConfig.Grid.CellSize
	local firePart = Instance.new("Part")

	firePart.Name = `Fire_{x}_{y}`
	firePart.Anchored = true
	firePart.CanCollide = false
	firePart.CastShadow = false
	firePart.Material = Enum.Material.Neon
	firePart.Color = Color3.fromRGB(255, 98, 42)
	firePart.Transparency = 0.15
	firePart.Size = Vector3.new(cellSize * GameConfig.Bomb.FireWidthScale, 0.45, cellSize * GameConfig.Bomb.FireWidthScale)
	firePart.Position = GridUtils.GridToWorld(x, y) + Vector3.new(0, 0.15, 0)
	firePart:SetAttribute("GridX", x)
	firePart:SetAttribute("GridY", y)
	firePart:SetAttribute("CellType", CellTypes.Fire)

	return firePart
end

function ExplosionService:Init(arenaService, playerStateService, roundService)
	self._arenaService = arenaService
	self._playerStateService = playerStateService
	self._roundService = roundService
end

function ExplosionService:SetBombService(bombService)
	self._bombService = bombService
end

function ExplosionService:SetPowerupService(powerupService)
	self._powerupService = powerupService
end

function ExplosionService:SetCurseService(curseService)
	self._curseService = curseService
end

function ExplosionService:Start()
	local fireFolder = Workspace:FindFirstChild("Fire")
	if not fireFolder then
		fireFolder = Instance.new("Folder")
		fireFolder.Name = "Fire"
		fireFolder.Parent = Workspace
	end

	self._fireFolder = fireFolder
end

function ExplosionService:ExplodeBomb(bomb)
	if not self._bombService then
		return
	end

	local blastCells = self:CalculateBlastCells(bomb.x, bomb.y, bomb.firePower)

	self._bombService:RemoveBomb(bomb)
	self:ApplyExplosion(blastCells)
end

function ExplosionService:CalculateBlastCells(originX: number, originY: number, firePower: number)
	local blastCells = {
		{
			x = originX,
			y = originY,
			key = GridUtils.ToKey(originX, originY),
			createsFire = true,
			blocksFurtherBlast = false,
		},
	}

	for _, direction in pairs(GridUtils.Directions) do
		for distance = 1, firePower do
			local x = originX + direction.X * distance
			local y = originY + direction.Y * distance
			local cell = self._arenaService:GetCell(x, y)

			if not cell then
				break
			end

			if cell.type == CellTypes.SolidWall then
				break
			end

			local blocksFurtherBlast = BLOCKING_CELL_TYPES[cell.type] == true
			table.insert(blastCells, {
				x = x,
				y = y,
				key = GridUtils.ToKey(x, y),
				previousCellType = cell.type,
				createsFire = not blocksFurtherBlast,
				blocksFurtherBlast = blocksFurtherBlast,
			})

			if cell.type == CellTypes.Bomb then
				local chainedBomb = self._bombService:GetBombAt(x, y)
				if chainedBomb then
					self._bombService:DetonateBomb(chainedBomb, GameConfig.Bomb.ChainDetonationDelaySeconds)
				end
			end

			if blocksFurtherBlast then
				break
			end
		end
	end

	return blastCells
end

function ExplosionService:ApplyExplosion(blastCells)
	local fireGeneration = self._fireGeneration
	local fireParts = {}
	local restoreCells = {}
	local fireCells = {}

	for _, blastCell in ipairs(blastCells) do
		local cell = self._arenaService:GetCell(blastCell.x, blastCell.y)
		if cell and cell.type ~= CellTypes.SolidWall then
			local previousCellType = cell.type

			if previousCellType ~= CellTypes.Bomb then
				if previousCellType == CellTypes.Powerup and self._powerupService then
					self._powerupService:RemovePowerupAt(blastCell.x, blastCell.y)
				end

				if previousCellType == CellTypes.Curse and self._curseService then
					self._curseService:RemoveCurseAt(blastCell.x, blastCell.y)
				end

				if DESTROYED_BY_FIRE[previousCellType] and not blastCell.createsFire then
					self._arenaService:SetCellType(blastCell.x, blastCell.y, CellTypes.Empty)
					if previousCellType == CellTypes.SoftBlock and self._powerupService then
						self._powerupService:RevealHiddenItem(blastCell.x, blastCell.y)
					end
					if previousCellType == CellTypes.SoftBlock and self._curseService then
						self._curseService:RevealHiddenItem(blastCell.x, blastCell.y)
					end
				elseif blastCell.createsFire then
					local restoreType = previousCellType
					if DESTROYED_BY_FIRE[previousCellType] then
						restoreType = CellTypes.Empty
					end

					table.insert(restoreCells, {
						x = blastCell.x,
						y = blastCell.y,
						restoreType = restoreType,
						destroyedSoftBlock = previousCellType == CellTypes.SoftBlock,
					})
				end
			end

			if previousCellType ~= CellTypes.Bomb and blastCell.createsFire then
				self._arenaService:SetCellType(blastCell.x, blastCell.y, CellTypes.Fire)

				table.insert(fireCells, {
					x = blastCell.x,
					y = blastCell.y,
					bounds = getFireBounds(blastCell.x, blastCell.y),
				})
				local firePart = createFirePart(blastCell.x, blastCell.y)
				firePart.Parent = self._fireFolder
				table.insert(fireParts, firePart)
			end
		end
	end

	self:_damagePlayersInFire(fireCells)

	task.delay(GameConfig.Bomb.FireLifetimeSeconds, function()
		self:ClearFire(fireParts, restoreCells, fireGeneration)
	end)
end

function ExplosionService:ClearFire(fireParts, restoreCells, fireGeneration: number?)
	for _, firePart in ipairs(fireParts) do
		firePart:Destroy()
	end

	if fireGeneration and fireGeneration ~= self._fireGeneration then
		return
	end

	for _, restoreCell in ipairs(restoreCells) do
		local cell = self._arenaService:GetCell(restoreCell.x, restoreCell.y)
		if cell and cell.type == CellTypes.Fire then
			self._arenaService:SetCellType(restoreCell.x, restoreCell.y, restoreCell.restoreType)
			if restoreCell.destroyedSoftBlock and self._powerupService then
				self._powerupService:RevealHiddenItem(restoreCell.x, restoreCell.y)
			end
			if restoreCell.destroyedSoftBlock and self._curseService then
				self._curseService:RevealHiddenItem(restoreCell.x, restoreCell.y)
			end
		end
	end
end

function ExplosionService:ClearAll()
	self._fireGeneration += 1

	if not self._fireFolder then
		return
	end

	for _, child in ipairs(self._fireFolder:GetChildren()) do
		child:Destroy()
	end
end

function ExplosionService:_damagePlayersInFire(fireCells)
	for _, player in ipairs(Players:GetPlayers()) do
		local state = self._playerStateService:GetState(player)
		local rootPart = getCharacterRoot(player)

		if state and state.isAlive and rootPart then
			if self:_positionTouchesFire(rootPart.Position, fireCells) then
				self._playerStateService:SetAlive(player, false)
				killCharacter(player)
			end
		end
	end

	self._roundService:CheckWinCondition()
end

function ExplosionService:_positionTouchesFire(position: Vector3, fireCells): boolean
	for _, fireCell in ipairs(fireCells) do
		if pointInBounds(position, fireCell.bounds) then
			return true
		end
	end

	return false
end

return ExplosionService
