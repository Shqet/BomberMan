local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CellTypes = require(Shared.CellTypes)
local CurseTypes = require(Shared.CurseTypes)
local GameConfig = require(Shared.GameConfig)
local GridUtils = require(Shared.GridUtils)

local CurseService = {}

CurseService._arenaService = nil
CurseService._playerStateService = nil
CurseService._roundService = nil
CurseService._bombService = nil
CurseService._cursesByKey = {}
CurseService._cursesFolder = nil
CurseService._lastDiarrheaBombAt = {}

local CURSE_ORDER = {
	CurseTypes.TurboSpeed,
	CurseTypes.SlowSpeed,
	CurseTypes.Diarrhea,
	CurseTypes.Constipation,
}

local CURSE_COLORS = {
	[CurseTypes.TurboSpeed] = Color3.fromRGB(90, 230, 255),
	[CurseTypes.SlowSpeed] = Color3.fromRGB(120, 120, 170),
	[CurseTypes.Diarrhea] = Color3.fromRGB(255, 216, 74),
	[CurseTypes.Constipation] = Color3.fromRGB(172, 92, 255),
}

local function getCharacterPosition(player: Player): Vector3?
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

local function getHumanoid(player: Player): Humanoid?
	local character = player.Character
	if not character then
		return nil
	end

	return character:FindFirstChildOfClass("Humanoid")
end

local function createCursePart(curseType: string, x: number, y: number)
	local cellSize = GameConfig.Grid.CellSize
	local part = Instance.new("Part")

	part.Name = `Curse_{curseType}_{x}_{y}`
	part.Shape = Enum.PartType.Ball
	part.Anchored = true
	part.CanCollide = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = CURSE_COLORS[curseType] or Color3.fromRGB(145, 91, 187)
	part.Size = Vector3.new(cellSize * 0.48, cellSize * 0.48, cellSize * 0.48)
	part.Position = GridUtils.GridToWorld(x, y) + Vector3.new(0, cellSize * 0.26, 0)
	part:SetAttribute("GridX", x)
	part:SetAttribute("GridY", y)
	part:SetAttribute("CurseType", curseType)

	return part
end

function CurseService:Init(arenaService, playerStateService, roundService)
	self._arenaService = arenaService
	self._playerStateService = playerStateService
	self._roundService = roundService
end

function CurseService:SetBombService(bombService)
	self._bombService = bombService
end

function CurseService:Start()
	local cursesFolder = Workspace:FindFirstChild("Curses")
	if not cursesFolder then
		cursesFolder = Instance.new("Folder")
		cursesFolder.Name = "Curses"
		cursesFolder.Parent = Workspace
	end

	self._cursesFolder = cursesFolder

	for _, player in ipairs(Players:GetPlayers()) do
		player.CharacterAdded:Connect(function()
			task.defer(function()
				self:_applyMovementForCurrentCurse(player)
			end)
		end)
	end

	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function()
			task.defer(function()
				self:_applyMovementForCurrentCurse(player)
			end)
		end)
	end)

	task.spawn(function()
		while true do
			self:_updatePickups()
			self:_updateActiveCurses()
			task.wait(0.1)
		end
	end)
end

function CurseService:ClearAll()
	for _, curse in pairs(self._cursesByKey) do
		curse.part:Destroy()
	end

	self._cursesByKey = {}
	self._lastDiarrheaBombAt = {}

	if self._cursesFolder then
		for _, child in ipairs(self._cursesFolder:GetChildren()) do
			child:Destroy()
		end
	end

	for _, player in ipairs(Players:GetPlayers()) do
		self:ClearCurse(player)
	end
end

function CurseService:PopulateHiddenCurses()
	local softBlockCells = self._arenaService:GetCellsByType(CellTypes.SoftBlock)
	local placedCount = 0

	for _, cell in ipairs(softBlockCells) do
		if not cell.hiddenItem then
			placedCount += 1
			cell.hiddenItem = {
				kind = "Curse",
				type = CURSE_ORDER[((placedCount - 1) % #CURSE_ORDER) + 1],
			}
		end

		if placedCount >= GameConfig.Curses.HiddenCount then
			break
		end
	end
end

function CurseService:RevealHiddenItem(x: number, y: number)
	local cell = self._arenaService:GetCell(x, y)
	if not cell or not cell.hiddenItem or cell.hiddenItem.kind ~= "Curse" then
		return
	end

	local curseType = cell.hiddenItem.type
	cell.hiddenItem = nil
	self:_spawnCurse(curseType, x, y)
end

function CurseService:RemoveCurseAt(x: number, y: number)
	local key = GridUtils.ToKey(x, y)
	local curse = self._cursesByKey[key]
	if not curse then
		return
	end

	self._cursesByKey[key] = nil
	if curse.part then
		curse.part:Destroy()
	end

	local cell = self._arenaService:GetCell(x, y)
	if cell and cell.type == CellTypes.Curse then
		self._arenaService:SetCellType(x, y, CellTypes.Empty)
	end
end

function CurseService:ApplyCurse(player: Player, curseType: string)
	local expiresAt = os.clock() + GameConfig.Curses.DurationSeconds
	self._playerStateService:SetCurse(player, curseType, expiresAt)
	self:_applyMovementForCurrentCurse(player)
end

function CurseService:ClearCurse(player: Player)
	local state = self._playerStateService:GetState(player)
	if not state then
		return
	end

	self._playerStateService:SetCurse(player, nil, nil)
	self._lastDiarrheaBombAt[player] = nil

	local humanoid = getHumanoid(player)
	if humanoid then
		humanoid.WalkSpeed = GameConfig.Player.DefaultWalkSpeed
	end
end

function CurseService:_spawnCurse(curseType: string, x: number, y: number)
	local key = GridUtils.ToKey(x, y)
	if self._cursesByKey[key] then
		return
	end

	self._arenaService:SetCellType(x, y, CellTypes.Curse)

	self._cursesByKey[key] = {
		type = curseType,
		x = x,
		y = y,
		key = key,
		part = createCursePart(curseType, x, y),
	}
	self._cursesByKey[key].part.Parent = self._cursesFolder
end

function CurseService:_pickupCurse(player: Player, curse)
	self:ApplyCurse(player, curse.type)
	self:RemoveCurseAt(curse.x, curse.y)
end

function CurseService:_updatePickups()
	if not self._roundService:IsPlaying() then
		return
	end

	for _, player in ipairs(Players:GetPlayers()) do
		local state = self._playerStateService:GetState(player)
		local position = getCharacterPosition(player)

		if state and state.isAlive and position then
			local x, y = GridUtils.WorldToGrid(position)
			local curse = self._cursesByKey[GridUtils.ToKey(x, y)]
			if curse then
				self:_pickupCurse(player, curse)
			end
		end
	end
end

function CurseService:_updateActiveCurses()
	local now = os.clock()

	for _, player in ipairs(Players:GetPlayers()) do
		local state = self._playerStateService:GetState(player)
		if state and state.currentCurse then
			if state.curseExpiresAt and now >= state.curseExpiresAt then
				self:ClearCurse(player)
			elseif state.currentCurse == CurseTypes.Diarrhea and self._bombService then
				local lastBombAt = self._lastDiarrheaBombAt[player] or 0
				if now - lastBombAt >= GameConfig.Curses.DiarrheaBombIntervalSeconds then
					self._lastDiarrheaBombAt[player] = now
					self._bombService:RequestPlaceBomb(player, true)
				end
			end
		end
	end
end

function CurseService:_applyMovementForCurrentCurse(player: Player)
	local state = self._playerStateService:GetState(player)
	local humanoid = getHumanoid(player)
	if not state or not humanoid then
		return
	end

	local speed = GameConfig.Player.DefaultWalkSpeed
	if state.currentCurse == CurseTypes.TurboSpeed then
		speed *= GameConfig.Curses.TurboSpeedMultiplier
	elseif state.currentCurse == CurseTypes.SlowSpeed then
		speed *= GameConfig.Curses.SlowSpeedMultiplier
	end

	humanoid.WalkSpeed = speed
end

return CurseService
