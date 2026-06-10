local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local RoundStates = require(Shared.RoundStates)

local RoundService = {}

RoundService._arenaService = nil
RoundService._playerStateService = nil
RoundService._remoteService = nil
RoundService._state = RoundStates.Waiting
RoundService._roundStartedAt = nil
RoundService._roundEndsAt = nil
RoundService._roundToken = 0
RoundService._roundStartingCallbacks = {}
RoundService._arenaGeneratedCallbacks = {}
RoundService._roundFinishedCallbacks = {}
RoundService._roundPlayerCount = 0

function RoundService:Init(arenaService, playerStateService, remoteService)
	self._arenaService = arenaService
	self._playerStateService = playerStateService
	self._remoteService = remoteService
end

function RoundService:Start()
	self:SetState(RoundStates.Waiting)

	Players.PlayerAdded:Connect(function()
		self:_tryStartCountdown()
	end)

	Players.PlayerRemoving:Connect(function()
		task.defer(function()
			self:CheckWinCondition()
		end)
	end)

	self:_tryStartCountdown()
end

function RoundService:GetState(): string
	return self._state
end

function RoundService:IsPlaying(): boolean
	return self._state == RoundStates.Playing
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

function RoundService:SetState(state: string, result)
	self._state = state
	self:_broadcastRoundState(result)
end

function RoundService:StartCountdown()
	if self._state ~= RoundStates.Waiting then
		return
	end

	self._roundToken += 1
	local token = self._roundToken

	self:SetState(RoundStates.Countdown)

	local loadingLeadSeconds = math.min(GameConfig.Round.CountdownSeconds, GameConfig.Round.LoadingLeadSeconds)
	task.delay(GameConfig.Round.CountdownSeconds - loadingLeadSeconds, function()
		if token ~= self._roundToken or self._state ~= RoundStates.Countdown then
			return
		end

		self:SetState(RoundStates.Loading)
	end)

	task.delay(GameConfig.Round.CountdownSeconds, function()
		if token ~= self._roundToken or (self._state ~= RoundStates.Countdown and self._state ~= RoundStates.Loading) then
			return
		end

		self:StartRound()
	end)
end

function RoundService:StartRound()
	self._roundToken += 1
	local token = self._roundToken

	local players = Players:GetPlayers()
	if #players == 0 then
		self:SetState(RoundStates.Waiting)
		return
	end

	self._roundPlayerCount = #players
	self._roundStartedAt = nil
	self._roundEndsAt = nil

	if self._state ~= RoundStates.Loading then
		self:SetState(RoundStates.Loading)
	end

	task.wait(GameConfig.Round.MinimumLoadingSeconds)

	local spawnCells = self._arenaService:GetSpawnCells()

	for _, callback in ipairs(self._roundStartingCallbacks) do
		callback()
	end

	self._arenaService:GenerateArena()

	for _, callback in ipairs(self._arenaGeneratedCallbacks) do
		callback()
	end

	self._arenaService:BuildArena()

	for index, player in ipairs(players) do
		local spawnIndex = ((index - 1) % #spawnCells) + 1
		self._playerStateService:ResetForRound(player, spawnIndex)
	end

	self:_spawnCharactersForRound(players, spawnCells)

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
		self:_tryStartCountdown()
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
	if not self._roundEndsAt then
		return 0
	end

	return math.max(0, math.ceil(self._roundEndsAt - os.clock()))
end

function RoundService:_tryStartCountdown()
	if self._state ~= RoundStates.Waiting then
		return
	end

	if #Players:GetPlayers() > 0 then
		self:StartCountdown()
	end
end

function RoundService:_spawnCharactersForRound(players, spawnCells)
	local remainingSpawns = #players
	local deadline = os.clock() + GameConfig.Round.SpawnTimeoutSeconds

	for index, player in ipairs(players) do
		local spawnIndex = ((index - 1) % #spawnCells) + 1
		task.spawn(function()
			self:_spawnCharacterAt(player, spawnCells[spawnIndex])
			remainingSpawns -= 1
		end)
	end

	while remainingSpawns > 0 and os.clock() < deadline do
		task.wait()
	end
end

function RoundService:_spawnCharacterAt(player: Player, spawnCell)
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

function RoundService:_broadcastRoundState(result)
	if not self._remoteService then
		return
	end

	self._remoteService:FireAll("RoundStateChanged", {
		state = self._state,
		remainingSeconds = self:GetRemainingSeconds(),
		result = result,
	})
end

return RoundService
