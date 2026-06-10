local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local RoundStates = require(Shared:WaitForChild("RoundStates"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RoundStateChanged = Remotes:WaitForChild("RoundStateChanged")
local PlayerStateChanged = Remotes:WaitForChild("PlayerStateChanged")
local LobbyStateChanged = Remotes:WaitForChild("LobbyStateChanged")
local RequestGameSnapshot = Remotes:WaitForChild("RequestGameSnapshot")
local GameSnapshot = Remotes:WaitForChild("GameSnapshot")
local SetLobbyReady = Remotes:WaitForChild("SetLobbyReady")

local HudModules = script.Parent:WaitForChild("HudModules")
local UiFactory = require(HudModules:WaitForChild("UiFactory"))
local RoundStatusView = require(HudModules:WaitForChild("RoundStatusView"))
local StatsView = require(HudModules:WaitForChild("StatsView"))
local CupsView = require(HudModules:WaitForChild("CupsView"))
local LobbyView = require(HudModules:WaitForChild("LobbyView"))

local localPlayer = Players.LocalPlayer
local DYNAMIC_HUD_UPDATE_INTERVAL = 0.2

local playerStates = {}
local latestRound = {
	state = RoundStates.Waiting,
	remainingSeconds = 0,
	receivedAt = os.clock(),
	result = nil,
}
local latestLobby = {
	minimumPlayers = GameConfig.Lobby.MinimumPlayers,
	playerCount = 0,
	readyCount = 0,
	players = {},
}
local localCurseReceivedAt = nil

local _, root = UiFactory.createGui(localPlayer)
local roundStatusView = RoundStatusView.new(root, UiFactory)
local statsView = StatsView.new(root, UiFactory)
local cupsView = CupsView.new(root, UiFactory)
local lobbyView = LobbyView.new(root, UiFactory)

local function getPlayerName(userId: number): string
	local player = Players:GetPlayerByUserId(userId)
	if player then
		return player.DisplayName
	end

	return tostring(userId)
end

local function getResultText()
	local result = latestRound.result
	if not result then
		return nil
	end

	if result.matchWinnerUserId then
		return `Match winner: {getPlayerName(result.matchWinnerUserId)}`
	end

	if result.type == "Winner" and result.winnerUserId then
		return `Round winner: {getPlayerName(result.winnerUserId)}`
	end

	if result.type == "Draw" then
		return "Draw"
	end

	return nil
end

local function updateHud()
	local localState = playerStates[localPlayer.UserId]

	roundStatusView:update(latestRound, getResultText())
	lobbyView:update(latestLobby, latestRound.state, localPlayer)
	statsView:update(localState, localCurseReceivedAt)
	cupsView:update(playerStates)
end

local function updateDynamicHud()
	local localState = playerStates[localPlayer.UserId]

	roundStatusView:update(latestRound, getResultText())
	statsView:update(localState, localCurseReceivedAt)
end

local function applyRoundState(payload)
	latestRound = {
		state = payload.state or RoundStates.Waiting,
		remainingSeconds = payload.remainingSeconds or 0,
		receivedAt = os.clock(),
		result = payload.result,
	}
end

local function applyPlayerState(userId, state)
	playerStates[userId] = state

	if userId == localPlayer.UserId then
		localCurseReceivedAt = if state and state.currentCurse then os.clock() else nil
	end
end

local function applyGameSnapshot(snapshot)
	if not snapshot then
		return
	end

	if snapshot.round then
		applyRoundState(snapshot.round)
	end

	if snapshot.lobby then
		latestLobby = snapshot.lobby
	end

	if snapshot.playerStates then
		table.clear(playerStates)

		for userId, state in pairs(snapshot.playerStates) do
			applyPlayerState(tonumber(userId) or userId, state)
		end
	end

	updateHud()
end

RoundStateChanged.OnClientEvent:Connect(function(payload)
	applyRoundState(payload or {})
	updateHud()
end)

PlayerStateChanged.OnClientEvent:Connect(function(userId, state)
	applyPlayerState(userId, state)
	updateHud()
end)

LobbyStateChanged.OnClientEvent:Connect(function(payload)
	latestLobby = payload or latestLobby
	updateHud()
end)

GameSnapshot.OnClientEvent:Connect(applyGameSnapshot)

lobbyView.readyButton.Activated:Connect(function()
	if latestRound.state ~= RoundStates.Waiting then
		return
	end

	SetLobbyReady:FireServer(not LobbyView.isLocalReady(latestLobby, localPlayer))
end)

Players.PlayerAdded:Connect(updateHud)
Players.PlayerRemoving:Connect(function(player)
	playerStates[player.UserId] = nil
	updateHud()
end)

local dynamicHudAccumulator = 0
RunService.Heartbeat:Connect(function(deltaTime)
	dynamicHudAccumulator += deltaTime
	if dynamicHudAccumulator < DYNAMIC_HUD_UPDATE_INTERVAL then
		return
	end

	dynamicHudAccumulator = 0
	updateDynamicHud()
end)

RequestGameSnapshot:FireServer()
updateHud()
