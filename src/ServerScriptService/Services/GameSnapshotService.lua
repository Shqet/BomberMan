local Players = game:GetService("Players")

local GameSnapshotService = {}

GameSnapshotService._remoteService = nil
GameSnapshotService._roundService = nil
GameSnapshotService._lobbyService = nil
GameSnapshotService._playerStateService = nil

function GameSnapshotService:Init(remoteService, roundService, lobbyService, playerStateService)
	self._remoteService = remoteService
	self._roundService = roundService
	self._lobbyService = lobbyService
	self._playerStateService = playerStateService
end

function GameSnapshotService:Start()
	self._remoteService:GetEvent("RequestGameSnapshot").OnServerEvent:Connect(function(player)
		self:SendToPlayer(player)
	end)

	Players.PlayerAdded:Connect(function(player)
		task.delay(1, function()
			if player.Parent == Players then
				self:SendToPlayer(player)
			end
		end)
	end)
end

function GameSnapshotService:SendToPlayer(player: Player)
	if player.Parent ~= Players then
		return
	end

	self._remoteService:FireClient(player, "GameSnapshot", self:GetSnapshot())
end

function GameSnapshotService:GetSnapshot()
	return {
		round = self._roundService:GetSnapshot(),
		lobby = self._lobbyService:GetSnapshot(),
		playerStates = self._playerStateService:GetAllPublicStates(),
	}
end

return GameSnapshotService
