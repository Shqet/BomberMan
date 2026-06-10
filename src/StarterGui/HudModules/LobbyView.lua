local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local RoundStates = require(Shared:WaitForChild("RoundStates"))

local LobbyView = {}
LobbyView.__index = LobbyView

function LobbyView.new(root: Instance, uiFactory)
	local self = setmetatable({}, LobbyView)

	self._uiFactory = uiFactory
	self._panel = uiFactory.createPanel(
		root,
		"LobbyPanel",
		Vector2.new(0.5, 1),
		UDim2.new(0.5, 0, 1, -16),
		UDim2.new(0, 360, 0, 220)
	)
	uiFactory.createVerticalLayout(self._panel, 6)

	self._title = uiFactory.createLabel("Title", self._panel, 18, true)
	self._title.LayoutOrder = 1
	self._title.TextXAlignment = Enum.TextXAlignment.Center
	self._status = uiFactory.createLabel("Status", self._panel, 14, false)
	self._status.LayoutOrder = 2
	self._status.TextXAlignment = Enum.TextXAlignment.Center
	self._rows = {}
	self.readyButton = uiFactory.createButton("ReadyButton", self._panel)
	self.readyButton.LayoutOrder = 100

	return self
end

function LobbyView.isLocalReady(latestLobby, localPlayer: Player): boolean
	for _, playerInfo in ipairs(latestLobby.players) do
		if playerInfo.userId == localPlayer.UserId then
			return playerInfo.isReady == true
		end
	end

	return false
end

function LobbyView.isReadyToStart(latestLobby): boolean
	local minimumPlayers = latestLobby.minimumPlayers or GameConfig.Lobby.MinimumPlayers
	local playerCount = latestLobby.playerCount or 0
	local readyCount = latestLobby.readyCount or 0

	return playerCount >= minimumPlayers and readyCount >= playerCount
end

function LobbyView:_updateRows(latestLobby)
	local usedRows = 0

	for _, playerInfo in ipairs(latestLobby.players) do
		usedRows += 1
		local row = self._rows[usedRows]
		if not row then
			row = self._uiFactory.createLabel(`LobbyPlayer{usedRows}`, self._panel, 14, false)
			self._rows[usedRows] = row
		end

		row.LayoutOrder = 10 + usedRows
		row.Visible = true
		row.Text = `{playerInfo.displayName}: {if playerInfo.isReady then "ready" else "waiting"}`
	end

	for index = usedRows + 1, #self._rows do
		self._rows[index].Visible = false
	end
end

function LobbyView:update(latestLobby, roundState: string, localPlayer: Player)
	self._panel.Visible = roundState == RoundStates.Waiting and not LobbyView.isReadyToStart(latestLobby)
	if not self._panel.Visible then
		return
	end

	local minimumPlayers = latestLobby.minimumPlayers or GameConfig.Lobby.MinimumPlayers
	self._title.Text = "Lobby"
	self._status.Text = `Ready {latestLobby.readyCount or 0}/{latestLobby.playerCount or 0} - minimum {minimumPlayers}`
	self.readyButton.Text = if LobbyView.isLocalReady(latestLobby, localPlayer) then "Cancel Ready" else "Ready"
	self:_updateRows(latestLobby)
end

return LobbyView
