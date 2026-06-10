local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)

local SpawnService = {}

SpawnService._arenaService = nil
SpawnService._playerStateService = nil

function SpawnService:Init(arenaService, playerStateService)
	self._arenaService = arenaService
	self._playerStateService = playerStateService
end

local function getHumanoid(player: Player): Humanoid?
	local character = player.Character
	if not character then
		return nil
	end

	return character:FindFirstChildOfClass("Humanoid")
end

function SpawnService:SpawnPlayersForRound(players, spawnCells)
	local remainingSpawns = #players
	local deadline = os.clock() + GameConfig.Round.SpawnTimeoutSeconds

	for index, player in ipairs(players) do
		local spawnIndex = ((index - 1) % #spawnCells) + 1
		self._playerStateService:ResetForRound(player, spawnIndex)

		task.spawn(function()
			self:_spawnCharacterAt(player, spawnCells[spawnIndex])
			remainingSpawns -= 1
		end)
	end

	while remainingSpawns > 0 and os.clock() < deadline do
		task.wait()
	end
end

function SpawnService:SetPlayersFrozen(players, isFrozen: boolean)
	for _, player in ipairs(players) do
		local humanoid = getHumanoid(player)
		if humanoid then
			humanoid.WalkSpeed = if isFrozen then 0 else GameConfig.Player.DefaultWalkSpeed
		end
	end
end

function SpawnService:_spawnCharacterAt(player: Player, spawnCell)
	player:LoadCharacter()

	local character = player.Character
	local deadline = os.clock() + GameConfig.Round.SpawnTimeoutSeconds
	while (not character or not character:FindFirstChild("HumanoidRootPart")) and os.clock() < deadline do
		task.wait()
		character = player.Character
	end

	if not character then
		return
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.JumpPower = 0
		humanoid.JumpHeight = 0
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	end

	if character:FindFirstChild("HumanoidRootPart") then
		local pivot = self._arenaService:GetCellWorldCFrame(spawnCell.x, spawnCell.y) + Vector3.new(0, 4, 0)
		character:PivotTo(pivot)
	end
end

return SpawnService
