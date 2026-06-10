local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)

local PlayerStateService = {}

PlayerStateService._states = {}
PlayerStateService._remoteService = nil

local function createDefaultState()
	return {
		isAlive = true,
		spawnIndex = nil,
		maxBombs = GameConfig.Player.DefaultMaxBombs,
		activeBombs = 0,
		firePower = GameConfig.Player.DefaultFirePower,
		currentCurse = nil,
		curseExpiresAt = nil,
		cups = 0,
	}
end

local function toPublicState(state)
	return {
		isAlive = state.isAlive,
		spawnIndex = state.spawnIndex,
		maxBombs = state.maxBombs,
		activeBombs = state.activeBombs,
		firePower = state.firePower,
		currentCurse = state.currentCurse,
		curseExpiresAt = state.curseExpiresAt,
		cups = state.cups,
	}
end

function PlayerStateService:Init(remoteService)
	self._remoteService = remoteService
end

function PlayerStateService:Start()
	for _, player in ipairs(Players:GetPlayers()) do
		self:InitPlayer(player)
	end

	Players.PlayerAdded:Connect(function(player)
		self:InitPlayer(player)
		task.delay(1, function()
			if player.Parent == Players then
				self:_sendAllPlayerStatesTo(player)
			end
		end)
	end)

	Players.PlayerRemoving:Connect(function(player)
		self._states[player] = nil
	end)
end

function PlayerStateService:InitPlayer(player: Player)
	if self._states[player] then
		return self._states[player]
	end

	local state = createDefaultState()
	self._states[player] = state
	self:_broadcastPlayerState(player)

	return state
end

function PlayerStateService:ResetForRound(player: Player, spawnIndex: number)
	local state = self._states[player] or self:InitPlayer(player)

	state.isAlive = true
	state.spawnIndex = spawnIndex
	state.maxBombs = GameConfig.Player.DefaultMaxBombs
	state.activeBombs = 0
	state.firePower = GameConfig.Player.DefaultFirePower
	state.currentCurse = nil
	state.curseExpiresAt = nil

	self:_broadcastPlayerState(player)
	return state
end

function PlayerStateService:GetState(player: Player)
	return self._states[player]
end

function PlayerStateService:GetPublicState(player: Player)
	local state = self:GetState(player)
	if not state then
		return nil
	end

	return toPublicState(state)
end

function PlayerStateService:GetAlivePlayers()
	local alivePlayers = {}

	for player, state in pairs(self._states) do
		if player.Parent == Players and state.isAlive then
			table.insert(alivePlayers, player)
		end
	end

	return alivePlayers
end

function PlayerStateService:SetAlive(player: Player, isAlive: boolean)
	local state = self._states[player]
	if not state or state.isAlive == isAlive then
		return
	end

	state.isAlive = isAlive
	self:_broadcastPlayerState(player)
end

function PlayerStateService:IncrementActiveBombs(player: Player)
	local state = assert(self._states[player], "Player state must exist before changing bombs")
	state.activeBombs += 1
	self:_broadcastPlayerState(player)
end

function PlayerStateService:DecrementActiveBombs(player: Player)
	local state = assert(self._states[player], "Player state must exist before changing bombs")
	state.activeBombs = math.max(0, state.activeBombs - 1)
	self:_broadcastPlayerState(player)
end

function PlayerStateService:AddMaxBombs(player: Player, amount: number)
	local state = assert(self._states[player], "Player state must exist before applying powerups")
	state.maxBombs += amount
	self:_broadcastPlayerState(player)
end

function PlayerStateService:AddFirePower(player: Player, amount: number)
	local state = assert(self._states[player], "Player state must exist before applying powerups")
	state.firePower += amount
	self:_broadcastPlayerState(player)
end

function PlayerStateService:AddCups(player: Player, amount: number): number
	local state = assert(self._states[player], "Player state must exist before awarding cups")
	state.cups += amount
	self:_broadcastPlayerState(player)

	return state.cups
end

function PlayerStateService:SetCurse(player: Player, curseType: string?, expiresAt: number?)
	local state = assert(self._states[player], "Player state must exist before applying curses")
	state.currentCurse = curseType
	state.curseExpiresAt = expiresAt
	self:_broadcastPlayerState(player)
end

function PlayerStateService:_broadcastPlayerState(player: Player)
	if not self._remoteService then
		return
	end

	self._remoteService:FireAll("PlayerStateChanged", player.UserId, self:GetPublicState(player))
end

function PlayerStateService:_sendAllPlayerStatesTo(recipient: Player)
	if not self._remoteService then
		return
	end

	for player in pairs(self._states) do
		if player.Parent == Players then
			self._remoteService:FireClient(recipient, "PlayerStateChanged", player.UserId, self:GetPublicState(player))
		end
	end
end

return PlayerStateService
