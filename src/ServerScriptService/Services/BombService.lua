local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BombStates = require(Shared.BombStates)
local CellTypes = require(Shared.CellTypes)
local CurseTypes = require(Shared.CurseTypes)
local GameConfig = require(Shared.GameConfig)
local GridUtils = require(Shared.GridUtils)

local BombService = {}

BombService._arenaService = nil
BombService._playerStateService = nil
BombService._roundService = nil
BombService._remoteService = nil
BombService._explosionService = nil
BombService._bombsByKey = {}
BombService._bombsFolder = nil

local PLACEABLE_BOMB_CELLS = {
	[CellTypes.Empty] = true,
	[CellTypes.Spawn] = true,
	[CellTypes.Fire] = true,
}

local function getCharacterDominantGridCell(player: Player): (number?, number?)
	local character = player.Character
	if not character then
		return nil, nil
	end

	local pivot, size = character:GetBoundingBox()
	local halfSize = size / 2
	local minX = pivot.Position.X - halfSize.X
	local maxX = pivot.Position.X + halfSize.X
	local minZ = pivot.Position.Z - halfSize.Z
	local maxZ = pivot.Position.Z + halfSize.Z
	local centerX, centerY = GridUtils.WorldToGrid(pivot.Position)
	local bestX = centerX
	local bestY = centerY
	local bestArea = -math.huge

	for y = centerY - 1, centerY + 1 do
		for x = centerX - 1, centerX + 1 do
			if GridUtils.IsInsideGrid(x, y) then
				local cellCenter = GridUtils.GridToWorld(x, y)
				local cellHalfSize = GameConfig.Grid.CellSize / 2
				local cellMinX = cellCenter.X - cellHalfSize
				local cellMaxX = cellCenter.X + cellHalfSize
				local cellMinZ = cellCenter.Z - cellHalfSize
				local cellMaxZ = cellCenter.Z + cellHalfSize
				local overlapX = math.max(0, math.min(maxX, cellMaxX) - math.max(minX, cellMinX))
				local overlapZ = math.max(0, math.min(maxZ, cellMaxZ) - math.max(minZ, cellMinZ))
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

local function characterOverlapsGridCell(player: Player, x: number, y: number): boolean
	local character = player.Character
	if not character then
		return false
	end

	local pivot, size = character:GetBoundingBox()
	local halfSize = size / 2
	local minX = pivot.Position.X - halfSize.X
	local maxX = pivot.Position.X + halfSize.X
	local minZ = pivot.Position.Z - halfSize.Z
	local maxZ = pivot.Position.Z + halfSize.Z
	local cellCenter = GridUtils.GridToWorld(x, y)
	local cellHalfSize = GameConfig.Grid.CellSize / 2
	local cellMinX = cellCenter.X - cellHalfSize
	local cellMaxX = cellCenter.X + cellHalfSize
	local cellMinZ = cellCenter.Z - cellHalfSize
	local cellMaxZ = cellCenter.Z + cellHalfSize

	return math.min(maxX, cellMaxX) > math.max(minX, cellMinX)
		and math.min(maxZ, cellMaxZ) > math.max(minZ, cellMinZ)
end

local function createBombPart(x: number, y: number)
	local cellSize = GameConfig.Grid.CellSize
	local bombPart = Instance.new("Part")

	bombPart.Name = `Bomb_{x}_{y}`
	bombPart.Shape = Enum.PartType.Ball
	bombPart.Anchored = true
	bombPart.CanCollide = false
	bombPart.CastShadow = false
	bombPart.Material = Enum.Material.SmoothPlastic
	bombPart.Color = Color3.fromRGB(18, 18, 22)
	bombPart.Size = Vector3.new(cellSize * 0.68, cellSize * 0.68, cellSize * 0.68)
	bombPart.Position = GridUtils.GridToWorld(x, y) + Vector3.new(0, cellSize * 0.34, 0)
	bombPart:SetAttribute("GridX", x)
	bombPart:SetAttribute("GridY", y)
	bombPart:SetAttribute("CellType", CellTypes.Bomb)

	return bombPart
end

local function createBombBlockerPart(x: number, y: number)
	local cellSize = GameConfig.Grid.CellSize
	local blockerPart = Instance.new("Part")

	blockerPart.Name = `BombBlocker_{x}_{y}`
	blockerPart.Anchored = true
	blockerPart.CanCollide = false
	blockerPart.CanTouch = false
	blockerPart.CanQuery = false
	blockerPart.CastShadow = false
	blockerPart.Transparency = 1
	blockerPart.Size = Vector3.new(cellSize, cellSize * 1.6, cellSize)
	blockerPart.Position = GridUtils.GridToWorld(x, y) + Vector3.new(0, cellSize * 0.8, 0)

	return blockerPart
end

function BombService:Init(arenaService, playerStateService, roundService, remoteService, explosionService)
	self._arenaService = arenaService
	self._playerStateService = playerStateService
	self._roundService = roundService
	self._remoteService = remoteService
	self._explosionService = explosionService
end

function BombService:Start()
	local bombsFolder = Workspace:FindFirstChild("Bombs")
	if not bombsFolder then
		bombsFolder = Instance.new("Folder")
		bombsFolder.Name = "Bombs"
		bombsFolder.Parent = Workspace
	end

	self._bombsFolder = bombsFolder

	self._remoteService:GetEvent("RequestPlaceBomb").OnServerEvent:Connect(function(player, requestedX, requestedY)
		self:RequestPlaceBomb(player, false, requestedX, requestedY)
	end)

	task.spawn(function()
		while true do
			self:_updateBombPassAllowedPlayers()
			task.wait(0.1)
		end
	end)
end

function BombService:RequestPlaceBomb(player: Player, suppressWarning: boolean?, requestedX: number?, requestedY: number?)
	local canPlace, reason, x, y = self:CanPlaceBomb(player, requestedX, requestedY)
	if not canPlace then
		if not suppressWarning then
			warn(`Bomb rejected for {player.Name}: {reason}`)
		end
		return false, reason
	end

	return true, self:PlaceBomb(player, x, y)
end

function BombService:CanPlaceBomb(player: Player, requestedX: number?, requestedY: number?): (boolean, string?, number?, number?)
	if not self._roundService:IsPlaying() then
		return false, "RoundNotPlaying"
	end

	local state = self._playerStateService:GetState(player)
	if not state then
		return false, "MissingPlayerState"
	end

	if not state.isAlive then
		return false, "PlayerDead"
	end

	if state.currentCurse == CurseTypes.Constipation then
		return false, "CurseBlocksBombs"
	end

	if state.activeBombs >= state.maxBombs then
		return false, "BombLimitReached"
	end

	local x, y = getCharacterDominantGridCell(player)
	if not x or not y then
		return false, "MissingCharacter"
	end

	if typeof(requestedX) == "number" and typeof(requestedY) == "number" then
		requestedX = math.floor(requestedX)
		requestedY = math.floor(requestedY)

		if math.abs(requestedX - x) <= 1 and math.abs(requestedY - y) <= 1 then
			x = requestedX
			y = requestedY
		end
	end

	if not self._arenaService:IsInsideGrid(x, y) then
		return false, "OutsideArena"
	end

	local cell = self._arenaService:GetCell(x, y)
	if not cell then
		return false, "CellBlocked"
	end

	local key = GridUtils.ToKey(x, y)
	if self._bombsByKey[key] then
		return false, "CellHasBomb"
	end

	if PLACEABLE_BOMB_CELLS[cell.type] ~= true then
		return false, `CellTypeBlocked:{cell.type}`
	end

	return true, nil, x, y
end

function BombService:PlaceBomb(player: Player, x: number, y: number)
	local state = assert(self._playerStateService:GetState(player), "Player state must exist before placing bombs")
	local key = GridUtils.ToKey(x, y)
	local cell = assert(self._arenaService:GetCell(x, y), "Bomb cell must exist")

	local bomb = {
		owner = player,
		x = x,
		y = y,
		key = key,
		firePower = state.firePower,
		state = BombStates.Ticking,
		placedAt = os.clock(),
		explodesAt = os.clock() + GameConfig.Bomb.FuseSeconds,
		previousCellType = cell.type,
		passAllowedPlayers = self:_getPlayersInCell(x, y),
		part = createBombPart(x, y),
		blockerPart = createBombBlockerPart(x, y),
	}

	bomb.part.Parent = self._bombsFolder
	bomb.blockerPart.Parent = self._bombsFolder
	self._bombsByKey[key] = bomb
	self._arenaService:SetCellType(x, y, CellTypes.Bomb)
	self._playerStateService:IncrementActiveBombs(player)

	task.delay(GameConfig.Bomb.FuseSeconds, function()
		self:DetonateBomb(bomb, 0)
	end)

	return bomb
end

function BombService:DetonateBomb(bomb, delaySeconds: number?)
	if bomb.state ~= BombStates.Ticking then
		return
	end

	bomb.state = BombStates.Detonating
	if bomb.part then
		bomb.part.Color = Color3.fromRGB(255, 177, 66)
	end

	task.delay(delaySeconds or 0, function()
		if self._bombsByKey[bomb.key] ~= bomb or bomb.state ~= BombStates.Detonating then
			return
		end

		bomb.state = BombStates.Exploding

		if self._explosionService then
			self._explosionService:ExplodeBomb(bomb)
		else
			bomb.state = BombStates.Exploded
			self:RemoveBomb(bomb)
		end
	end)
end

function BombService:RemoveBomb(bomb)
	if self._bombsByKey[bomb.key] ~= bomb then
		return
	end

	self._bombsByKey[bomb.key] = nil

	local cell = self._arenaService:GetCell(bomb.x, bomb.y)
	if cell and cell.type == CellTypes.Bomb then
		self._arenaService:SetCellType(bomb.x, bomb.y, bomb.previousCellType)
	end

	if bomb.part then
		bomb.part:Destroy()
	end

	if bomb.blockerPart then
		bomb.blockerPart:Destroy()
	end

	if bomb.owner and bomb.owner.Parent == Players then
		self._playerStateService:DecrementActiveBombs(bomb.owner)
	end

	bomb.state = BombStates.Exploded
end

function BombService:GetBombAt(x: number, y: number)
	return self._bombsByKey[GridUtils.ToKey(x, y)]
end

function BombService:ClearAll()
	for _, bomb in pairs(table.clone(self._bombsByKey)) do
		self:RemoveBomb(bomb)
	end
end

function BombService:_getPlayersInCell(x: number, y: number)
	local passAllowedPlayers = {}

	for _, player in ipairs(Players:GetPlayers()) do
		if characterOverlapsGridCell(player, x, y) then
			passAllowedPlayers[player] = true
		end
	end

	return passAllowedPlayers
end

function BombService:_updateBombPassAllowedPlayers()
	for _, bomb in pairs(self._bombsByKey) do
		for player in pairs(table.clone(bomb.passAllowedPlayers)) do
			if not characterOverlapsGridCell(player, bomb.x, bomb.y) then
				bomb.passAllowedPlayers[player] = nil
			end
		end

		bomb.blockerPart.CanCollide = next(bomb.passAllowedPlayers) == nil
	end
end

return BombService
