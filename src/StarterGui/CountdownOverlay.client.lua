local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local RoundStates = require(Shared:WaitForChild("RoundStates"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RoundStateChanged = Remotes:WaitForChild("RoundStateChanged")
local RequestGameSnapshot = Remotes:WaitForChild("RequestGameSnapshot")
local GameSnapshot = Remotes:WaitForChild("GameSnapshot")

local localPlayer = Players.LocalPlayer
local countdownEndsAt = 0
local countdownStartedAt = nil

local gui = Instance.new("ScreenGui")
gui.Name = "BlastGridCountdownOverlay"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 100
gui.Parent = localPlayer:WaitForChild("PlayerGui")

local overlay = Instance.new("Frame")
overlay.Name = "Overlay"
overlay.BackgroundColor3 = Color3.fromRGB(10, 12, 15)
overlay.BorderSizePixel = 0
overlay.Size = UDim2.fromScale(1, 1)
overlay.Visible = false
overlay.Parent = gui

local label = Instance.new("TextLabel")
label.Name = "Label"
label.AnchorPoint = Vector2.new(0.5, 0.5)
label.BackgroundTransparency = 1
label.Font = Enum.Font.GothamBold
label.Position = UDim2.fromScale(0.5, 0.5)
label.Size = UDim2.new(0, 320, 0, 48)
label.Text = ""
label.TextColor3 = Color3.fromRGB(245, 247, 250)
label.TextSize = 24
label.TextXAlignment = Enum.TextXAlignment.Center
label.TextYAlignment = Enum.TextYAlignment.Center
label.Parent = overlay

local function updateOverlay()
	local remainingSeconds = math.max(0, countdownEndsAt - os.clock())
	local shouldShowCountdown = remainingSeconds > 0

	if shouldShowCountdown then
		countdownStartedAt = countdownStartedAt or os.clock()
		label.Text = tostring(math.max(1, math.ceil(remainingSeconds)))
	elseif countdownStartedAt then
		countdownStartedAt = nil
	end

	local countdownTimedOut = countdownStartedAt ~= nil and os.clock() - countdownStartedAt > 6
	overlay.Visible = shouldShowCountdown and not countdownTimedOut
end

local function applyRoundState(payload)
	local roundState = if payload then payload.state else RoundStates.Waiting

	if roundState == RoundStates.Countdown then
		countdownEndsAt = os.clock() + (payload.remainingSeconds or GameConfig.Round.CountdownSeconds)
	elseif roundState == RoundStates.Playing then
		countdownEndsAt = 0
	end

	updateOverlay()
end

RoundStateChanged.OnClientEvent:Connect(applyRoundState)

GameSnapshot.OnClientEvent:Connect(function(snapshot)
	if snapshot and snapshot.round then
		applyRoundState(snapshot.round)
	end
end)

RunService.RenderStepped:Connect(updateOverlay)
RequestGameSnapshot:FireServer()
updateOverlay()
