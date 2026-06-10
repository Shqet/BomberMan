local ReplicatedStorage = game:GetService("ReplicatedStorage")

local REMOTE_EVENTS = {
	"RequestPlaceBomb",
	"SetLobbyReady",
	"RequestGameSnapshot",
	"GameSnapshot",
	"LobbyStateChanged",
	"RoundStateChanged",
	"PlayerStateChanged",
	"ArenaChanged",
}

local RemoteService = {}

RemoteService._remotesFolder = nil
RemoteService._events = {}

function RemoteService:Start()
	local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotesFolder then
		remotesFolder = Instance.new("Folder")
		remotesFolder.Name = "Remotes"
		remotesFolder.Parent = ReplicatedStorage
	end

	self._remotesFolder = remotesFolder

	for _, remoteName in ipairs(REMOTE_EVENTS) do
		local remote = remotesFolder:FindFirstChild(remoteName)
		if not remote then
			remote = Instance.new("RemoteEvent")
			remote.Name = remoteName
			remote.Parent = remotesFolder
		end

		self._events[remoteName] = remote
	end
end

function RemoteService:GetEvent(remoteName: string): RemoteEvent
	local remote = self._events[remoteName]
	assert(remote ~= nil, `RemoteEvent is not registered: {remoteName}`)

	return remote
end

function RemoteService:FireAll(remoteName: string, ...)
	self:GetEvent(remoteName):FireAllClients(...)
end

function RemoteService:FireClient(player: Player, remoteName: string, ...)
	self:GetEvent(remoteName):FireClient(player, ...)
end

return RemoteService
