local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CellTypes = require(Shared.CellTypes)
local GameConfig = require(Shared.GameConfig)
local GridUtils = require(Shared.GridUtils)
local PowerupTypes = require(Shared.PowerupTypes)

local PowerupService = {}

PowerupService._arenaService = nil
PowerupService._playerStateService = nil
PowerupService._roundService = nil
PowerupService._powerupsByKey = {}
PowerupService._powerupsFolder = nil

local POWERUP_COLORS = {
	[PowerupTypes.Bomb] = Color3.fromRGB(64, 111, 255),
	[PowerupTypes.Fire] = Color3.fromRGB(255, 126, 46),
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

local function createPowerupPart(powerupType: string, x: number, y: number)
	local cellSize = GameConfig.Grid.CellSize
	local part = Instance.new("Part")

	part.Name = `Powerup_{powerupType}_{x}_{y}`
	part.Shape = Enum.PartType.Ball
	part.Anchored = true
	part.CanCollide = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = POWERUP_COLORS[powerupType] or Color3.fromRGB(245, 204, 76)
	part.Size = Vector3.new(cellSize * 0.42, cellSize * 0.42, cellSize * 0.42)
	part.Position = GridUtils.GridToWorld(x, y) + Vector3.new(0, cellSize * 0.24, 0)
	part:SetAttribute("GridX", x)
	part:SetAttribute("GridY", y)
	part:SetAttribute("PowerupType", powerupType)

	return part
end

function PowerupService:Init(arenaService, playerStateService, roundService)
	self._arenaService = arenaService
	self._playerStateService = playerStateService
	self._roundService = roundService
end

function PowerupService:Start()
	local powerupsFolder = Workspace:FindFirstChild("Powerups")
	if not powerupsFolder then
		powerupsFolder = Instance.new("Folder")
		powerupsFolder.Name = "Powerups"
		powerupsFolder.Parent = Workspace
	end

	self._powerupsFolder = powerupsFolder

	task.spawn(function()
		while true do
			self:_updatePickups()
			task.wait(0.1)
		end
	end)
end

function PowerupService:ClearAll()
	for _, powerup in pairs(self._powerupsByKey) do
		powerup.part:Destroy()
	end

	self._powerupsByKey = {}

	if self._powerupsFolder then
		for _, child in ipairs(self._powerupsFolder:GetChildren()) do
			child:Destroy()
		end
	end
end

function PowerupService:PopulateHiddenPowerups()
	local softBlockCells = self._arenaService:GetCellsByType(CellTypes.SoftBlock)
	local powerupPlan = {}

	for _ = 1, GameConfig.Powerups.BombCount do
		table.insert(powerupPlan, PowerupTypes.Bomb)
	end

	for _ = 1, GameConfig.Powerups.FireCount do
		table.insert(powerupPlan, PowerupTypes.Fire)
	end

	for index, powerupType in ipairs(powerupPlan) do
		local cell = softBlockCells[index]
		if not cell then
			break
		end

		cell.hiddenItem = {
			kind = "Powerup",
			type = powerupType,
		}
	end
end

function PowerupService:RevealHiddenItem(x: number, y: number)
	local cell = self._arenaService:GetCell(x, y)
	if not cell or not cell.hiddenItem or cell.hiddenItem.kind ~= "Powerup" then
		return
	end

	local powerupType = cell.hiddenItem.type
	cell.hiddenItem = nil
	self:_spawnPowerup(powerupType, x, y)
end

function PowerupService:RemovePowerupAt(x: number, y: number)
	local key = GridUtils.ToKey(x, y)
	local powerup = self._powerupsByKey[key]
	if not powerup then
		return
	end

	self._powerupsByKey[key] = nil
	if powerup.part then
		powerup.part:Destroy()
	end

	local cell = self._arenaService:GetCell(x, y)
	if cell and cell.type == CellTypes.Powerup then
		self._arenaService:SetCellType(x, y, CellTypes.Empty)
	end
end

function PowerupService:_spawnPowerup(powerupType: string, x: number, y: number)
	local key = GridUtils.ToKey(x, y)
	if self._powerupsByKey[key] then
		return
	end

	self._arenaService:SetCellType(x, y, CellTypes.Powerup)

	self._powerupsByKey[key] = {
		type = powerupType,
		x = x,
		y = y,
		key = key,
		part = createPowerupPart(powerupType, x, y),
	}
	self._powerupsByKey[key].part.Parent = self._powerupsFolder
end

function PowerupService:_pickupPowerup(player: Player, powerup)
	if powerup.type == PowerupTypes.Bomb then
		self._playerStateService:AddMaxBombs(player, 1)
	elseif powerup.type == PowerupTypes.Fire then
		self._playerStateService:AddFirePower(player, 1)
	end

	self:RemovePowerupAt(powerup.x, powerup.y)
end

function PowerupService:_updatePickups()
	if not self._roundService:IsPlaying() then
		return
	end

	for _, player in ipairs(Players:GetPlayers()) do
		local state = self._playerStateService:GetState(player)
		local position = getCharacterPosition(player)

		if state and state.isAlive and position then
			local x, y = GridUtils.WorldToGrid(position)
			local powerup = self._powerupsByKey[GridUtils.ToKey(x, y)]
			if powerup then
				self:_pickupPowerup(player, powerup)
			end
		end
	end
end

return PowerupService
