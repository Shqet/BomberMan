local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CellTypes = require(Shared.CellTypes)
local GameConfig = require(Shared.GameConfig)
local GridGeometry = require(Shared.GridGeometry)
local GridUtils = require(Shared.GridUtils)
local MonsterTypes = require(Shared.MonsterTypes)

local MonsterService = {}

MonsterService._arenaService = nil
MonsterService._playerStateService = nil
MonsterService._roundService = nil
MonsterService._monsters = {}
MonsterService._monstersFolder = nil
MonsterService._playerSpawnCells = {}
MonsterService._random = Random.new()

local DIRECTIONS = {
	GridUtils.Directions.Up,
	GridUtils.Directions.Down,
	GridUtils.Directions.Left,
	GridUtils.Directions.Right,
}

local MONSTER_COLORS = {
	[MonsterTypes.YellowBall] = Color3.fromRGB(255, 174, 45),
	[MonsterTypes.BlueCloud] = Color3.fromRGB(84, 186, 255),
}

local MONSTER_VISUAL_UPDATE_INTERVAL_SECONDS = 1 / 30

local function getMonsterWorldPosition(x: number, y: number): Vector3
	return GridUtils.GridToWorld(x, y) + Vector3.new(0, GameConfig.Grid.CellSize * 0.45, 0)
end

local function getCharacterRootPosition(player: Player): Vector3?
	local character = player.Character
	if not character then
		return nil
	end

	local rootPart = character:FindFirstChild("HumanoidRootPart")
	if not rootPart or not rootPart:IsA("BasePart") then
		return nil
	end

	return rootPart.Position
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

local function createMonsterPart(monsterType: string, x: number, y: number)
	local cellSize = GameConfig.Grid.CellSize
	local part = Instance.new("Part")

	part.Name = `{monsterType}_{x}_{y}`
	part.Shape = Enum.PartType.Ball
	part.Anchored = true
	part.CanCollide = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = MONSTER_COLORS[monsterType] or Color3.fromRGB(255, 255, 255)
	part.Size = Vector3.new(cellSize * 0.62, cellSize * 0.62, cellSize * 0.62)
	part.Position = getMonsterWorldPosition(x, y)
	part:SetAttribute("MonsterType", monsterType)
	part:SetAttribute("GridX", x)
	part:SetAttribute("GridY", y)

	if monsterType == MonsterTypes.BlueCloud then
		part.Transparency = 0.18
		part.Material = Enum.Material.Neon
	end

	return part
end

function MonsterService:Init(arenaService, playerStateService, roundService)
	self._arenaService = arenaService
	self._playerStateService = playerStateService
	self._roundService = roundService
end

function MonsterService:Start()
	local monstersFolder = Workspace:FindFirstChild("Monsters")
	if not monstersFolder then
		monstersFolder = Instance.new("Folder")
		monstersFolder.Name = "Monsters"
		monstersFolder.Parent = Workspace
	end

	self._monstersFolder = monstersFolder

	local visualUpdateAccumulator = 0
	RunService.Heartbeat:Connect(function(deltaTime)
		visualUpdateAccumulator += deltaTime
		if visualUpdateAccumulator < MONSTER_VISUAL_UPDATE_INTERVAL_SECONDS then
			return
		end

		visualUpdateAccumulator = 0
		self:_updateMonsterVisuals(os.clock())
	end)

	task.spawn(function()
		while true do
			self:_updateMonsters()
			task.wait(0.1)
		end
	end)
end

function MonsterService:ClearAll()
	for _, monster in pairs(self._monsters) do
		if monster.part then
			monster.part:Destroy()
		end
	end

	self._monsters = {}
	self._playerSpawnCells = {}

	if self._monstersFolder then
		for _, child in ipairs(self._monstersFolder:GetChildren()) do
			child:Destroy()
		end
	end
end

function MonsterService:SpawnForRound(roundPlayers)
	roundPlayers = roundPlayers or Players:GetPlayers()
	self._playerSpawnCells = self:_getPlayerSpawnCells(roundPlayers)

	local playerCount = #roundPlayers
	local missingPlayers = math.max(0, GameConfig.Player.MaxPlayers - playerCount)
	local yellowCount = missingPlayers * GameConfig.Monsters.YellowPerMissingPlayer

	for _ = 1, yellowCount do
		self:_spawnMonster(MonsterTypes.YellowBall)
	end

	for _ = 1, GameConfig.Monsters.BlueCloudCount do
		self:_spawnMonster(MonsterTypes.BlueCloud)
	end
end

function MonsterService:_spawnMonster(monsterType: string)
	local spawnCell = self:_getNextSpawnCell(monsterType)
	if not spawnCell then
		return
	end

	local direction = DIRECTIONS[self._random:NextInteger(1, #DIRECTIONS)]
	local moveInterval = if monsterType == MonsterTypes.BlueCloud
		then GameConfig.Monsters.BlueMoveIntervalSeconds
		else GameConfig.Monsters.YellowMoveIntervalSeconds

	local monster = {
		type = monsterType,
		x = spawnCell.x,
		y = spawnCell.y,
		direction = direction,
		nextMoveAt = os.clock() + moveInterval,
		moveInterval = moveInterval,
		visualX = spawnCell.x,
		visualY = spawnCell.y,
		moveFromX = spawnCell.x,
		moveFromY = spawnCell.y,
		moveToX = spawnCell.x,
		moveToY = spawnCell.y,
		moveStartedAt = 0,
		moveDuration = 0,
		bounds = GridGeometry.GetCellBounds(spawnCell.x, spawnCell.y, GameConfig.Monsters.HitboxScale),
		part = createMonsterPart(monsterType, spawnCell.x, spawnCell.y),
	}

	monster.part.Parent = self._monstersFolder
	table.insert(self._monsters, monster)
end

function MonsterService:_getNextSpawnCell(monsterType: string)
	local candidates = {}

	for y = GameConfig.Grid.Height, 1, -1 do
		for x = GameConfig.Grid.Width, 1, -1 do
			local cell = self._arenaService:GetCell(x, y)
			local canSpawnOnCell = cell and (cell.type == CellTypes.Empty or cell.type == CellTypes.Spawn)
			if canSpawnOnCell
				and self:_canMonsterEnterCell(monsterType, x, y)
				and not cell.spawnIndex
				and self:_isFarEnoughFromPlayerSpawns(x, y)
			then
				table.insert(candidates, cell)
			end
		end
	end

	for _, cell in ipairs(candidates) do
		if not self:_hasMonsterAt(cell.x, cell.y) then
			return cell
		end
	end

	return nil
end

function MonsterService:_getPlayerSpawnCells(roundPlayers)
	local spawnCells = self._arenaService:GetSpawnCells()
	local playerSpawnCells = {}

	for index in ipairs(roundPlayers) do
		local spawnIndex = ((index - 1) % #spawnCells) + 1
		local spawnCell = spawnCells[spawnIndex]
		if spawnCell then
			table.insert(playerSpawnCells, spawnCell)
		end
	end

	return playerSpawnCells
end

function MonsterService:_isFarEnoughFromPlayerSpawns(x: number, y: number): boolean
	for _, spawnCell in ipairs(self._playerSpawnCells) do
		local distance = math.abs(x - spawnCell.x) + math.abs(y - spawnCell.y)
		if distance < GameConfig.Monsters.MinimumSpawnDistanceFromPlayers then
			return false
		end
	end

	return true
end

function MonsterService:_updateMonsters()
	if not self._roundService:IsPlaying() then
		return
	end

	local now = os.clock()

	for index = #self._monsters, 1, -1 do
		local monster = self._monsters[index]
		if self:_isMonsterOnFire(monster) then
			self:_removeMonster(index)
		else
			if now >= monster.nextMoveAt then
				self:_moveMonster(monster, now)
			end

			self:_damagePlayersTouchingMonster(monster)
		end
	end
end

function MonsterService:_moveMonster(monster, now: number)
	local turnChance = if monster.type == MonsterTypes.BlueCloud
		then GameConfig.Monsters.BlueRandomTurnChance
		else GameConfig.Monsters.YellowRandomTurnChance

	if self._random:NextNumber() <= turnChance then
		monster.direction = DIRECTIONS[self._random:NextInteger(1, #DIRECTIONS)]
	end

	local nextX = monster.x + monster.direction.X
	local nextY = monster.y + monster.direction.Y

	if not self:_canMonsterEnterCell(monster.type, nextX, nextY) then
		monster.direction = self:_pickAvailableDirection(monster) or monster.direction
		nextX = monster.x + monster.direction.X
		nextY = monster.y + monster.direction.Y
	end

	if self:_canMonsterEnterCell(monster.type, nextX, nextY) then
		monster.moveFromX = monster.visualX or monster.x
		monster.moveFromY = monster.visualY or monster.y
		monster.moveToX = nextX
		monster.moveToY = nextY
		monster.moveStartedAt = now
		monster.moveDuration = monster.moveInterval * 0.9
		monster.x = nextX
		monster.y = nextY
		monster.part:SetAttribute("GridX", monster.x)
		monster.part:SetAttribute("GridY", monster.y)
	end

	monster.nextMoveAt = now + monster.moveInterval
end

function MonsterService:_updateMonsterVisuals(now: number)
	for _, monster in ipairs(self._monsters) do
		if monster.moveDuration > 0 then
			local alpha = math.clamp((now - monster.moveStartedAt) / monster.moveDuration, 0, 1)
			monster.visualX = monster.moveFromX + (monster.moveToX - monster.moveFromX) * alpha
			monster.visualY = monster.moveFromY + (monster.moveToY - monster.moveFromY) * alpha
			monster.part.Position = getMonsterWorldPosition(monster.visualX, monster.visualY)
			monster.bounds = GridGeometry.GetCellBounds(monster.visualX, monster.visualY, GameConfig.Monsters.HitboxScale)

			if alpha >= 1 then
				monster.moveDuration = 0
				monster.visualX = monster.moveToX
				monster.visualY = monster.moveToY
				monster.bounds = GridGeometry.GetCellBounds(monster.visualX, monster.visualY, GameConfig.Monsters.HitboxScale)
			end
		end
	end
end

function MonsterService:_pickAvailableDirection(monster)
	local availableDirections = {}

	for _, direction in ipairs(DIRECTIONS) do
		local x = monster.x + direction.X
		local y = monster.y + direction.Y
		if self:_canMonsterEnterCell(monster.type, x, y) then
			table.insert(availableDirections, direction)
		end
	end

	if #availableDirections == 0 then
		return nil
	end

	return availableDirections[self._random:NextInteger(1, #availableDirections)]
end

function MonsterService:_canMonsterEnterCell(monsterType: string, x: number, y: number): boolean
	if not GridUtils.IsInsideGrid(x, y) then
		return false
	end

	local cell = self._arenaService:GetCell(x, y)
	if not cell then
		return false
	end

	if cell.type == CellTypes.SolidWall or cell.type == CellTypes.Bomb then
		return false
	end

	if monsterType == MonsterTypes.YellowBall and cell.type == CellTypes.SoftBlock then
		return false
	end

	return true
end

function MonsterService:_hasMonsterAt(x: number, y: number): boolean
	for _, monster in ipairs(self._monsters) do
		if monster.x == x and monster.y == y then
			return true
		end
	end

	return false
end

function MonsterService:_isMonsterOnFire(monster): boolean
	local cell = self._arenaService:GetCell(monster.x, monster.y)
	return cell ~= nil and cell.type == CellTypes.Fire
end

function MonsterService:_removeMonster(index: number)
	local monster = self._monsters[index]
	if monster and monster.part then
		monster.part:Destroy()
	end

	table.remove(self._monsters, index)
end

function MonsterService:_damagePlayersTouchingMonster(monster)
	for _, player in ipairs(Players:GetPlayers()) do
		local state = self._playerStateService:GetState(player)
		local rootPosition = getCharacterRootPosition(player)

		if state and state.isAlive and rootPosition then
			if GridGeometry.PointInBounds(rootPosition, monster.bounds) then
				self._playerStateService:SetAlive(player, false)
				killCharacter(player)
				self._roundService:CheckWinCondition()
			end
		end
	end
end

return MonsterService
