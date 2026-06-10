local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CellTypes = require(Shared.CellTypes)
local GameConfig = require(Shared.GameConfig)
local GridGeometry = require(Shared.GridGeometry)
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

function ExplosionService:ExplodeBomb(bomb, chainContext)
	if not self._bombService then
		return
	end

	chainContext = chainContext or {
		revealedPickupKeys = {},
	}

	local blastCells = self:CalculateBlastCells(bomb.x, bomb.y, bomb.firePower, chainContext)

	self._bombService:RemoveBomb(bomb)
	self:ApplyExplosion(blastCells, chainContext)
end

function ExplosionService:CalculateBlastCells(originX: number, originY: number, firePower: number, chainContext)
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
					self._bombService:DetonateBomb(chainedBomb, GameConfig.Bomb.ChainDetonationDelaySeconds, chainContext)
				end
			end

			if blocksFurtherBlast then
				break
			end
		end
	end

	return blastCells
end

function ExplosionService:ApplyExplosion(blastCells, chainContext)
	local fireGeneration = self._fireGeneration
	local fireContext = {
		fireParts = {},
		restoreCells = {},
		fireCells = {},
	}

	for _, blastCell in ipairs(blastCells) do
		local cell = self._arenaService:GetCell(blastCell.x, blastCell.y)
		if cell and cell.type ~= CellTypes.SolidWall then
			local previousCellType = cell.type

			if previousCellType ~= CellTypes.Bomb then
				local isPickupImmune = self:_isPickupImmuneInChain(blastCell.x, blastCell.y, previousCellType, chainContext)
				if not isPickupImmune then
					self:_removeBurnablePickup(blastCell.x, blastCell.y, previousCellType)
				end

				if DESTROYED_BY_FIRE[previousCellType] and not blastCell.createsFire and not isPickupImmune then
					self:_destroyCellAt(blastCell.x, blastCell.y, previousCellType, chainContext)
				elseif blastCell.createsFire then
					self:_queueRestoreCell(fireContext.restoreCells, blastCell.x, blastCell.y, previousCellType)
				end
			end

			if previousCellType ~= CellTypes.Bomb and blastCell.createsFire then
				self:_createFireAt(fireContext, blastCell.x, blastCell.y)
			end
		end
	end

	self:_damagePlayersInFire(fireContext.fireCells)

	task.delay(GameConfig.Bomb.FireLifetimeSeconds, function()
		self:ClearFire(fireContext.fireParts, fireContext.restoreCells, fireGeneration, chainContext)
	end)
end

function ExplosionService:_isPickupImmuneInChain(x: number, y: number, previousCellType: string, chainContext): boolean
	if previousCellType ~= CellTypes.Powerup and previousCellType ~= CellTypes.Curse then
		return false
	end

	return chainContext
		and chainContext.revealedPickupKeys
		and chainContext.revealedPickupKeys[GridUtils.ToKey(x, y)] == true
end

function ExplosionService:_removeBurnablePickup(x: number, y: number, previousCellType: string)
	if previousCellType == CellTypes.Powerup and self._powerupService then
		self._powerupService:RemovePowerupAt(x, y)
	end

	if previousCellType == CellTypes.Curse and self._curseService then
		self._curseService:RemoveCurseAt(x, y)
	end
end

function ExplosionService:_destroyCellAt(x: number, y: number, previousCellType: string, chainContext)
	self._arenaService:SetCellType(x, y, CellTypes.Empty)

	if previousCellType == CellTypes.SoftBlock then
		self:_revealHiddenItemsAt(x, y, chainContext)
	end
end

function ExplosionService:_queueRestoreCell(restoreCells, x: number, y: number, previousCellType: string)
	local restoreType = previousCellType
	if DESTROYED_BY_FIRE[previousCellType] then
		restoreType = CellTypes.Empty
	end

	table.insert(restoreCells, {
		x = x,
		y = y,
		restoreType = restoreType,
		destroyedSoftBlock = previousCellType == CellTypes.SoftBlock,
	})
end

function ExplosionService:_createFireAt(explosionContext, x: number, y: number)
	self._arenaService:SetCellType(x, y, CellTypes.Fire, false)

	table.insert(explosionContext.fireCells, {
		x = x,
		y = y,
		bounds = GridGeometry.GetFireBounds(x, y),
	})

	local firePart = createFirePart(x, y)
	firePart.Parent = self._fireFolder
	table.insert(explosionContext.fireParts, firePart)
end

function ExplosionService:ClearFire(fireParts, restoreCells, fireGeneration: number?, chainContext)
	for _, firePart in ipairs(fireParts) do
		firePart:Destroy()
	end

	if fireGeneration and fireGeneration ~= self._fireGeneration then
		return
	end

	for _, restoreCell in ipairs(restoreCells) do
		local cell = self._arenaService:GetCell(restoreCell.x, restoreCell.y)
		if cell and cell.type == CellTypes.Fire then
			self._arenaService:SetCellType(restoreCell.x, restoreCell.y, restoreCell.restoreType, false)
			if restoreCell.destroyedSoftBlock then
				self:_revealHiddenItemsAt(restoreCell.x, restoreCell.y, chainContext)
			end
		end
	end
end

function ExplosionService:_revealHiddenItemsAt(x: number, y: number, chainContext)
	local cell = self._arenaService:GetCell(x, y)
	if chainContext and chainContext.revealedPickupKeys and cell and cell.hiddenItem then
		local kind = cell.hiddenItem.kind
		if kind == "Powerup" or kind == "Curse" then
			chainContext.revealedPickupKeys[GridUtils.ToKey(x, y)] = true
		end
	end

	if self._powerupService then
		self._powerupService:RevealHiddenItem(x, y)
	end

	if self._curseService then
		self._curseService:RevealHiddenItem(x, y)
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
		if GridGeometry.PointInBounds(position, fireCell.bounds) then
			return true
		end
	end

	return false
end

return ExplosionService
