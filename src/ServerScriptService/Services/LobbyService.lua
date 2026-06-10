local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local RoundStates = require(Shared.RoundStates)

local LobbyService = {}

LobbyService._roundService = nil
LobbyService._remoteService = nil
LobbyService._readyByPlayer = {}

function LobbyService:Init(roundService, remoteService)
	self._roundService = roundService
	self._remoteService = remoteService
end

function LobbyService:Start()
	self._remoteService:GetEvent("SetLobbyReady").OnServerEvent:Connect(function(player, isReady)
		self:SetReady(player, isReady == true)
	end)

	Players.PlayerAdded:Connect(function(player)
		self._readyByPlayer[player] = false
		self:_tryCancelCountdownForNewPlayer()
		self:_broadcastLobbyState()
	end)

	Players.PlayerRemoving:Connect(function(player)
		self._readyByPlayer[player] = nil
		task.defer(function()
			self:_tryCancelCountdown()
			self:_broadcastLobbyState()
			self:_tryStartCountdown()
		end)
	end)

	self._roundService:OnStateChanged(function(state)
		if state == RoundStates.Waiting then
			self:ResetReady()
		elseif state == RoundStates.Countdown then
			self:_broadcastLobbyState()
		end
	end)

	for _, player in ipairs(Players:GetPlayers()) do
		self._readyByPlayer[player] = false
	end

	self:_broadcastLobbyState()
end

function LobbyService:SetReady(player: Player, isReady: boolean)
	if self._roundService:GetState() ~= RoundStates.Waiting then
		return
	end

	if player.Parent ~= Players then
		return
	end

	self._readyByPlayer[player] = isReady
	self:_broadcastLobbyState()
	self:_tryStartCountdown()
end

function LobbyService:ResetReady()
	for _, player in ipairs(Players:GetPlayers()) do
		self._readyByPlayer[player] = false
	end

	self:_broadcastLobbyState()
end

function LobbyService:GetSnapshot()
	return self:_getLobbySnapshot()
end

function LobbyService:_getLobbySnapshot()
	local players = Players:GetPlayers()
	table.sort(players, function(left, right)
		return left.UserId < right.UserId
	end)

	local readyCount = 0
	local playerSnapshots = {}

	for _, player in ipairs(players) do
		local isReady = self._readyByPlayer[player] == true
		if isReady then
			readyCount += 1
		end

		table.insert(playerSnapshots, {
			userId = player.UserId,
			displayName = player.DisplayName,
			isReady = isReady,
		})
	end

	return {
		minimumPlayers = GameConfig.Lobby.MinimumPlayers,
		playerCount = #players,
		readyCount = readyCount,
		players = playerSnapshots,
	}
end

function LobbyService:_canStartCountdown(): boolean
	if self._roundService:GetState() ~= RoundStates.Waiting then
		return false
	end

	local players = Players:GetPlayers()
	if #players < GameConfig.Lobby.MinimumPlayers then
		return false
	end

	for _, player in ipairs(players) do
		if self._readyByPlayer[player] ~= true then
			return false
		end
	end

	return true
end

function LobbyService:_tryStartCountdown()
	if self:_canStartCountdown() then
		self._roundService:StartCountdown()
	end
end

function LobbyService:_tryCancelCountdown()
	if (self._roundService:GetState() == RoundStates.Countdown or self._roundService:IsPreparingRound())
		and #Players:GetPlayers() < GameConfig.Lobby.MinimumPlayers
	then
		self._roundService:CancelCountdown()
	end
end

function LobbyService:_tryCancelCountdownForNewPlayer()
	if self._roundService:GetState() == RoundStates.Countdown or self._roundService:IsPreparingRound() then
		self._roundService:CancelCountdown()
	end
end

function LobbyService:_broadcastLobbyState()
	if not self._remoteService then
		return
	end

	self._remoteService:FireAll("LobbyStateChanged", self:_getLobbySnapshot())
end

return LobbyService
