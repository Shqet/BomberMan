local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)

local MatchService = {}

MatchService._playerStateService = nil

function MatchService:Init(playerStateService)
	self._playerStateService = playerStateService
end

function MatchService:HandleRoundFinished(result)
	if not result or result.type ~= "Winner" or not result.winnerUserId then
		return
	end

	local winner = Players:GetPlayerByUserId(result.winnerUserId)
	if not winner then
		return
	end

	local cups = self._playerStateService:AddCups(winner, 1)
	result.winnerCups = cups
	result.cupsToWin = GameConfig.Match.CupsToWin

	if cups >= GameConfig.Match.CupsToWin then
		result.matchWinnerUserId = winner.UserId
	end
end

return MatchService
