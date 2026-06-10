local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local RoundStates = require(Shared:WaitForChild("RoundStates"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RoundStateChanged = Remotes:WaitForChild("RoundStateChanged")
local PlayerStateChanged = Remotes:WaitForChild("PlayerStateChanged")

local localPlayer = Players.LocalPlayer
local playerStates = {}
local latestRound = {
	state = "Waiting",
	remainingSeconds = 0,
	receivedAt = os.clock(),
	result = nil,
}
local localCurseReceivedAt = nil
local loadingStartedAt = nil
local roundLoadingUntil = 0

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

local loadingOverlay = Instance.new("Frame")
loadingOverlay.Name = "LoadingOverlay"
loadingOverlay.BackgroundColor3 = Color3.fromRGB(10, 12, 15)
loadingOverlay.BorderSizePixel = 0
loadingOverlay.Size = UDim2.fromScale(1, 1)
loadingOverlay.Visible = false
loadingOverlay.ZIndex = 100
loadingOverlay.Parent = root

local loadingLabel = Instance.new("TextLabel")
loadingLabel.Name = "Label"
loadingLabel.AnchorPoint = Vector2.new(0.5, 0.5)
loadingLabel.BackgroundTransparency = 1
loadingLabel.Font = Enum.Font.GothamBold
loadingLabel.Position = UDim2.fromScale(0.5, 0.5)
loadingLabel.Size = UDim2.new(0, 320, 0, 48)
loadingLabel.Text = "Loading..."
loadingLabel.TextColor3 = Color3.fromRGB(245, 247, 250)
loadingLabel.TextSize = 24
loadingLabel.TextXAlignment = Enum.TextXAlignment.Center
loadingLabel.TextYAlignment = Enum.TextYAlignment.Center
loadingLabel.ZIndex = 101
loadingLabel.Parent = loadingOverlay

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

local function updateHud()
	local localState = playerStates[localPlayer.UserId]
	local roundState = latestRound.state
	local resultText = getResultText()

	local shouldShowLoading = os.clock() < roundLoadingUntil

	if shouldShowLoading then
		loadingStartedAt = loadingStartedAt or os.clock()
	elseif loadingStartedAt then
		loadingStartedAt = nil
	end

	local loadingTimedOut = loadingStartedAt ~= nil and os.clock() - loadingStartedAt > 6
	loadingOverlay.Visible = shouldShowLoading and not loadingTimedOut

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

RoundStateChanged.OnClientEvent:Connect(function(payload)
	latestRound = {
		state = payload.state or "Waiting",
		remainingSeconds = payload.remainingSeconds or 0,
		receivedAt = os.clock(),
		result = payload.result,
	}

	if latestRound.state == RoundStates.Countdown then
		roundLoadingUntil = os.clock() + GameConfig.Round.LoadingLeadSeconds
	elseif latestRound.state == RoundStates.Playing then
		roundLoadingUntil = 0
	end

	updateHud()
end)

PlayerStateChanged.OnClientEvent:Connect(function(userId, state)
	playerStates[userId] = state

	if userId == localPlayer.UserId then
		localCurseReceivedAt = if state and state.currentCurse then os.clock() else nil
	end

	updateHud()
end)

Players.PlayerAdded:Connect(updateHud)
Players.PlayerRemoving:Connect(function(player)
	playerStates[player.UserId] = nil
	updateHud()
end)

RunService.RenderStepped:Connect(updateHud)
updateHud()
