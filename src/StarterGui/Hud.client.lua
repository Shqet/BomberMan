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

local localPlayer = Players.LocalPlayer
local playerStates = {}
local latestRound = {
	state = "Waiting",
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

local gui = Instance.new("ScreenGui")
gui.Name = "BlastGridHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = localPlayer:WaitForChild("PlayerGui")

local root = Instance.new("Frame")
root.Name = "Root"
root.BackgroundTransparency = 1
root.Size = UDim2.fromScale(1, 1)
root.Parent = gui

local function createPanel(name: string, anchor: Vector2, position: UDim2, size: UDim2)
	local panel = Instance.new("Frame")
	panel.Name = name
	panel.AnchorPoint = anchor
	panel.Position = position
	panel.Size = size
	panel.BackgroundColor3 = Color3.fromRGB(17, 20, 24)
	panel.BackgroundTransparency = 0.12
	panel.BorderSizePixel = 0
	panel.Parent = root

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = panel

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 8)
	padding.PaddingBottom = UDim.new(0, 8)
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingRight = UDim.new(0, 10)
	padding.Parent = panel

	return panel
end

local function createLabel(name: string, parent: Instance, textSize: number, bold: boolean)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Font = if bold then Enum.Font.GothamBold else Enum.Font.Gotham
	label.TextColor3 = Color3.fromRGB(245, 247, 250)
	label.TextSize = textSize
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.TextWrapped = false
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Size = UDim2.new(1, 0, 0, textSize + 8)
	label.Parent = parent

	return label
end

local function createButton(name: string, parent: Instance)
	local button = Instance.new("TextButton")
	button.Name = name
	button.BackgroundColor3 = Color3.fromRGB(235, 184, 70)
	button.BorderSizePixel = 0
	button.Font = Enum.Font.GothamBold
	button.TextColor3 = Color3.fromRGB(24, 24, 24)
	button.TextSize = 16
	button.Size = UDim2.new(1, 0, 0, 40)
	button.AutoButtonColor = true
	button.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = button

	return button
end

local topPanel = createPanel("TopPanel", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 12), UDim2.new(0, 360, 0, 72))
local topLayout = Instance.new("UIListLayout")
topLayout.FillDirection = Enum.FillDirection.Vertical
topLayout.SortOrder = Enum.SortOrder.LayoutOrder
topLayout.Padding = UDim.new(0, 2)
topLayout.Parent = topPanel

local statusLabel = createLabel("Status", topPanel, 18, true)
statusLabel.TextXAlignment = Enum.TextXAlignment.Center
local timerLabel = createLabel("Timer", topPanel, 24, true)
timerLabel.TextXAlignment = Enum.TextXAlignment.Center

local statsPanel = createPanel("StatsPanel", Vector2.new(0, 0), UDim2.new(0, 12, 0, 84), UDim2.new(0, 220, 0, 132))
local statsLayout = Instance.new("UIListLayout")
statsLayout.FillDirection = Enum.FillDirection.Vertical
statsLayout.SortOrder = Enum.SortOrder.LayoutOrder
statsLayout.Padding = UDim.new(0, 4)
statsLayout.Parent = statsPanel

local bombsLabel = createLabel("Bombs", statsPanel, 15, false)
local fireLabel = createLabel("Fire", statsPanel, 15, false)
local curseLabel = createLabel("Curse", statsPanel, 15, false)
local aliveLabel = createLabel("Alive", statsPanel, 15, false)

local cupsPanel = createPanel("CupsPanel", Vector2.new(1, 0), UDim2.new(1, -12, 0, 84), UDim2.new(0, 240, 0, 160))
local cupsLayout = Instance.new("UIListLayout")
cupsLayout.FillDirection = Enum.FillDirection.Vertical
cupsLayout.SortOrder = Enum.SortOrder.LayoutOrder
cupsLayout.Padding = UDim.new(0, 4)
cupsLayout.Parent = cupsPanel

local cupsTitle = createLabel("Title", cupsPanel, 15, true)
cupsTitle.Text = "Cups"
local cupRows = {}

local lobbyPanel = createPanel("LobbyPanel", Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -16), UDim2.new(0, 360, 0, 220))
local lobbyLayout = Instance.new("UIListLayout")
lobbyLayout.FillDirection = Enum.FillDirection.Vertical
lobbyLayout.SortOrder = Enum.SortOrder.LayoutOrder
lobbyLayout.Padding = UDim.new(0, 6)
lobbyLayout.Parent = lobbyPanel

local lobbyTitle = createLabel("Title", lobbyPanel, 18, true)
lobbyTitle.LayoutOrder = 1
lobbyTitle.TextXAlignment = Enum.TextXAlignment.Center
local lobbyStatus = createLabel("Status", lobbyPanel, 14, false)
lobbyStatus.LayoutOrder = 2
lobbyStatus.TextXAlignment = Enum.TextXAlignment.Center
local lobbyRows = {}
local readyButton = createButton("ReadyButton", lobbyPanel)
readyButton.LayoutOrder = 100

local function formatSeconds(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local minutes = math.floor(seconds / 60)
	local rest = seconds % 60
	return string.format("%d:%02d", minutes, rest)
end

local function getRoundRemaining(): number
	local elapsed = os.clock() - latestRound.receivedAt
	return math.max(0, latestRound.remainingSeconds - elapsed)
end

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

local function updateCupRows()
	local usedRows = 0
	local sortedPlayers = Players:GetPlayers()
	table.sort(sortedPlayers, function(left, right)
		return left.UserId < right.UserId
	end)

	for _, player in ipairs(sortedPlayers) do
		usedRows += 1
		local row = cupRows[usedRows]
		if not row then
			row = createLabel(`Player{usedRows}`, cupsPanel, 14, false)
			cupRows[usedRows] = row
		end

		local state = playerStates[player.UserId]
		local cups = if state then state.cups else 0
		row.Visible = true
		row.Text = `{player.DisplayName}: {cups}/{GameConfig.Match.CupsToWin}`
	end

	for index = usedRows + 1, #cupRows do
		cupRows[index].Visible = false
	end
end

local function isLocalReady(): boolean
	for _, playerInfo in ipairs(latestLobby.players) do
		if playerInfo.userId == localPlayer.UserId then
			return playerInfo.isReady == true
		end
	end

	return false
end

local function isLobbyReadyToStart(): boolean
	local minimumPlayers = latestLobby.minimumPlayers or GameConfig.Lobby.MinimumPlayers
	local playerCount = latestLobby.playerCount or 0
	local readyCount = latestLobby.readyCount or 0

	return playerCount >= minimumPlayers and readyCount >= playerCount
end

local function updateLobbyRows()
	local usedRows = 0

	for _, playerInfo in ipairs(latestLobby.players) do
		usedRows += 1
		local row = lobbyRows[usedRows]
		if not row then
			row = createLabel(`LobbyPlayer{usedRows}`, lobbyPanel, 14, false)
			lobbyRows[usedRows] = row
		end

		row.LayoutOrder = 10 + usedRows
		row.Visible = true
		row.Text = `{playerInfo.displayName}: {if playerInfo.isReady then "ready" else "waiting"}`
	end

	for index = usedRows + 1, #lobbyRows do
		lobbyRows[index].Visible = false
	end
end

local function updateHud()
	local localState = playerStates[localPlayer.UserId]
	local roundState = latestRound.state
	local resultText = getResultText()

	if resultText then
		statusLabel.Text = resultText
	else
		statusLabel.Text = roundState
	end

	if roundState == RoundStates.Playing then
		timerLabel.Text = formatSeconds(getRoundRemaining())
	elseif roundState == RoundStates.Countdown then
		timerLabel.Text = `Starting in {math.ceil(getRoundRemaining())}`
	else
		timerLabel.Text = ""
	end

	lobbyPanel.Visible = roundState == RoundStates.Waiting and not isLobbyReadyToStart()
	if lobbyPanel.Visible then
		local minimumPlayers = latestLobby.minimumPlayers or GameConfig.Lobby.MinimumPlayers
		lobbyTitle.Text = "Lobby"
		lobbyStatus.Text = `Ready {latestLobby.readyCount or 0}/{latestLobby.playerCount or 0} - minimum {minimumPlayers}`
		readyButton.Text = if isLocalReady() then "Cancel Ready" else "Ready"
		updateLobbyRows()
	end

	if localState then
		local availableBombs = math.max(0, localState.maxBombs - localState.activeBombs)
		bombsLabel.Text = `Bombs: {availableBombs}/{localState.maxBombs}`
		fireLabel.Text = `Fire: {localState.firePower}`
		aliveLabel.Text = if localState.isAlive then "Status: alive" else "Status: out"

		if localState.currentCurse then
			local elapsed = if localCurseReceivedAt then os.clock() - localCurseReceivedAt else 0
			local remaining = math.max(0, GameConfig.Curses.DurationSeconds - elapsed)
			curseLabel.Text = `Curse: {localState.currentCurse} {math.ceil(remaining)}s`
		else
			curseLabel.Text = "Curse: none"
		end
	else
		bombsLabel.Text = "Bombs: -"
		fireLabel.Text = "Fire: -"
		curseLabel.Text = "Curse: none"
		aliveLabel.Text = "Status: -"
	end

	updateCupRows()
end

local function applyRoundState(payload)
	latestRound = {
		state = payload.state or "Waiting",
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

readyButton.Activated:Connect(function()
	if latestRound.state ~= RoundStates.Waiting then
		return
	end

	SetLobbyReady:FireServer(not isLocalReady())
end)

Players.PlayerAdded:Connect(updateHud)
Players.PlayerRemoving:Connect(function(player)
	playerStates[player.UserId] = nil
	updateHud()
end)

RunService.RenderStepped:Connect(updateHud)
RequestGameSnapshot:FireServer()
updateHud()
