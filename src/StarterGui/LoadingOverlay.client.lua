local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local RoundStates = require(Shared:WaitForChild("RoundStates"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RoundStateChanged = Remotes:WaitForChild("RoundStateChanged")

local localPlayer = Players.LocalPlayer
local loadingUntil = 0
local loadingStartedAt = nil

local gui = Instance.new("ScreenGui")
gui.Name = "BlastGridLoadingOverlay"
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
label.Text = "Loading..."
label.TextColor3 = Color3.fromRGB(245, 247, 250)
label.TextSize = 24
label.TextXAlignment = Enum.TextXAlignment.Center
label.TextYAlignment = Enum.TextYAlignment.Center
label.Parent = overlay

local function updateOverlay()
	local shouldShowLoading = os.clock() < loadingUntil

	if shouldShowLoading then
		loadingStartedAt = loadingStartedAt or os.clock()
	elseif loadingStartedAt then
		loadingStartedAt = nil
	end

	local loadingTimedOut = loadingStartedAt ~= nil and os.clock() - loadingStartedAt > 6
	overlay.Visible = shouldShowLoading and not loadingTimedOut
end

RoundStateChanged.OnClientEvent:Connect(function(payload)
	local roundState = if payload then payload.state else RoundStates.Waiting

	if roundState == RoundStates.Countdown then
		loadingUntil = os.clock() + GameConfig.Round.LoadingLeadSeconds
	elseif roundState == RoundStates.Playing then
		loadingUntil = 0
	end

	updateOverlay()
end)

RunService.RenderStepped:Connect(updateOverlay)
updateOverlay()
