local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local RoundStates = require(Shared.RoundStates)

local RoundService = {}

RoundService._arenaService = nil
RoundService._playerStateService = nil
RoundService._spawnService = nil
RoundService._remoteService = nil
RoundService._state = RoundStates.Waiting
RoundService._roundStartedAt = nil
RoundService._roundEndsAt = nil
RoundService._countdownEndsAt = nil
RoundService._latestResult = nil
RoundService._isPreparingRound = false
RoundService._roundToken = 0
RoundService._roundStartingCallbacks = {}
RoundService._arenaGeneratedCallbacks = {}
RoundService._roundFinishedCallbacks = {}
RoundService._stateChangedCallbacks = {}
RoundService._roundPlayerCount = 0

local function getHumanoid(player: Player): Humanoid?
	local character = player.Character
	if not character then
		return nil
	end

	return character:FindFirstChildOfClass("Humanoid")
end

function RoundService:Init(arenaService, playerStateService, spawnService, remoteService)
	self._arenaService = arenaService
	self._playerStateService = playerStateService
	self._spawnService = spawnService
	self._remoteService = remoteService
end

function RoundService:Start()
	self:SetState(RoundStates.Waiting)

	Players.PlayerAdded:Connect(function(player)
		task.defer(function()
			if self._state == RoundStates.Playing or self._state == RoundStates.Finished then
				self._playerStateService:SetAlive(player, false)
			end

			self:_sendRoundState(player, self._latestResult)
		end)

		task.delay(1, function()
			if player.Parent == Players then
				self:_sendRoundState(player, self._latestResult)
			end
		end)
	end)

	Players.PlayerRemoving:Connect(function()
		task.defer(function()
			self:CheckWinCondition()
		end)
	end)
end

function RoundService:GetState(): string
	return self._state
end

function RoundService:IsPlaying(): boolean
	return self._state == RoundStates.Playing
end

function RoundService:IsPreparingRound(): boolean
	return self._isPreparingRound
end

function RoundService:OnRoundStarting(callback)
	table.insert(self._roundStartingCallbacks, callback)
end

function RoundService:OnArenaGenerated(callback)
	table.insert(self._arenaGeneratedCallbacks, callback)
end

function RoundService:OnRoundFinished(callback)
	table.insert(self._roundFinishedCallbacks, callback)
end

function RoundService:OnStateChanged(callback)
	table.insert(self._stateChangedCallbacks, callback)
end

function RoundService:SetState(state: string, result)
	self._state = state
	self._latestResult = result
	self:_broadcastRoundState(result)

	for _, callback in ipairs(self._stateChangedCallbacks) do
		callback(state, result)
	end
end

function RoundService:StartCountdown()
	if self._state ~= RoundStates.Waiting or self._isPreparingRound then
		return
	end

	self._roundToken += 1
	local token = self._roundToken
	self._isPreparingRound = true

	local players = Players:GetPlayers()
	if #players < GameConfig.Lobby.MinimumPlayers then
		self._isPreparingRound = false
		self:SetState(RoundStates.Waiting)
		return
	end

	self:_prepareRound(players)
	if token ~= self._roundToken or not self._isPreparingRound then
		self:_setPlayersFrozen(Players:GetPlayers(), false)
		return
	end

	self._countdownEndsAt = os.clock() + GameConfig.Round.CountdownSeconds
	self._isPreparingRound = false
	self:SetState(RoundStates.Countdown)

	task.delay(GameConfig.Round.CountdownSeconds, function()
		if token ~= self._roundToken or self._state ~= RoundStates.Countdown then
			return
		end

		self:StartRound(token)
	end)
end

function RoundService:CancelCountdown()
	if self._state ~= RoundStates.Countdown and not self._isPreparingRound then
		return
	end

	self._roundToken += 1
	self._isPreparingRound = false
	self._countdownEndsAt = nil
	self:_setPlayersFrozen(Players:GetPlayers(), false)
	self:SetState(RoundStates.Waiting)
end

function RoundService:_prepareRound(players)
	self._roundPlayerCount = #players
	self._roundStartedAt = nil
	self._roundEndsAt = nil
	self._countdownEndsAt = nil

	task.wait(GameConfig.Round.MinimumLoadingSeconds)

	local spawnCells = self._arenaService:GetSpawnCells()

	for _, callback in ipairs(self._roundStartingCallbacks) do
		callback()
	end

	self._arenaService:GenerateArena()

	for _, callback in ipairs(self._arenaGeneratedCallbacks) do
		callback(players)
	end

	self._arenaService:BuildArena()

	self._spawnService:SpawnPlayersForRound(players, spawnCells)
	self:_setPlayersFrozen(players, true)
end

function RoundService:StartRound(token: number?)
	token = token or self._roundToken
	if #self._playerStateService:GetAlivePlayers() < GameConfig.Lobby.MinimumPlayers then
		self._roundToken += 1
		self:_setPlayersFrozen(Players:GetPlayers(), false)
		self:SetState(RoundStates.Waiting)
		return
	end

	self._countdownEndsAt = nil
	self._isPreparingRound = false
	self:_setPlayersFrozen(Players:GetPlayers(), false)
	self._roundStartedAt = os.clock()
	self._roundEndsAt = self._roundStartedAt + GameConfig.Round.DurationSeconds
	self:SetState(RoundStates.Playing)

	task.delay(GameConfig.Round.DurationSeconds, function()
		if token ~= self._roundToken or self._state ~= RoundStates.Playing then
			return
		end

		local alivePlayers = self._playerStateService:GetAlivePlayers()
		if #alivePlayers >= 2 then
			self:FinishRound({
				type = "Draw",
				reason = "TimerExpired",
				winnerUserId = nil,
			})
		else
			self:CheckWinCondition()
		end
	end)
end

function RoundService:FinishRound(result)
	if self._state == RoundStates.Finished then
		return
	end

	self._roundToken += 1

	for _, callback in ipairs(self._roundFinishedCallbacks) do
		callback(result)
	end

	self:SetState(RoundStates.Finished, result)

	task.delay(GameConfig.Round.ResultDelaySeconds, function()
		if self._state ~= RoundStates.Finished then
			return
		end

		self:SetState(RoundStates.Waiting)
	end)
end

function RoundService:CheckWinCondition()
	if self._state ~= RoundStates.Playing then
		return
	end

	local alivePlayers = self._playerStateService:GetAlivePlayers()
	if self._roundPlayerCount >= 2 and #alivePlayers == 1 then
		self:FinishRound({
			type = "Winner",
			reason = "LastAlive",
			winnerUserId = alivePlayers[1].UserId,
		})
	elseif self._roundPlayerCount >= 1 and #alivePlayers == 0 then
		self:FinishRound({
			type = "Draw",
			reason = "NoPlayersAlive",
			winnerUserId = nil,
		})
	end
end

function RoundService:GetRemainingSeconds(): number
	if self._state == RoundStates.Countdown and self._countdownEndsAt then
		return math.max(0, math.ceil(self._countdownEndsAt - os.clock()))
	end

	if not self._roundEndsAt then
		return 0
	end

	return math.max(0, math.ceil(self._roundEndsAt - os.clock()))
end

function RoundService:_setPlayersFrozen(players, isFrozen: boolean)
	for _, player in ipairs(players) do
		local humanoid = getHumanoid(player)
		if humanoid then
			humanoid.WalkSpeed = if isFrozen then 0 else GameConfig.Player.DefaultWalkSpeed
		end
	end
end

function RoundService:_broadcastRoundState(result)
	if not self._remoteService then
		return
	end

	self._remoteService:FireAll("RoundStateChanged", self:_getRoundStatePayload(result))
end

function RoundService:_sendRoundState(player: Player, result)
	if not self._remoteService then
		return
	end

	self._remoteService:FireClient(player, "RoundStateChanged", self:_getRoundStatePayload(result))
end

function RoundService:_getRoundStatePayload(result)
	return {
		state = self._state,
		remainingSeconds = self:GetRemainingSeconds(),
		result = result,
	}
end

return RoundService
