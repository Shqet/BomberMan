local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local RoundStates = require(Shared:WaitForChild("RoundStates"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RoundStateChanged = Remotes:WaitForChild("RoundStateChanged")
local PlayerStateChanged = Remotes:WaitForChild("PlayerStateChanged")
local RequestGameSnapshot = Remotes:WaitForChild("RequestGameSnapshot")
local GameSnapshot = Remotes:WaitForChild("GameSnapshot")

local localPlayer = Players.LocalPlayer
local playerModule = require(localPlayer:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule"))
local controls = playerModule:GetControls()
local controlsDisabledAt = nil
local latestRoundState = RoundStates.Waiting
local latestRemainingSeconds = 0
local latestRoundReceivedAt = os.clock()
local latestLocalState = nil
local controlsDisabledUntil = 0

local function disableJump(character)
	local humanoid = character:WaitForChild("Humanoid")

	humanoid.JumpPower = 0
	humanoid.JumpHeight = 0
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Freefall, false)
end

local function updateCamera()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end

	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.lookAt(
		GameConfig.Grid.Origin + Vector3.new(0, GameConfig.Camera.Height, 0),
		GameConfig.Grid.Origin,
		Vector3.new(0, 0, -1)
	)
end

local function setControlsEnabled(isEnabled: boolean)
	if isEnabled then
		controlsDisabledAt = nil
		controls:Enable()
	else
		controlsDisabledAt = os.clock()
		controls:Disable()
	end
end

if localPlayer.Character then
	disableJump(localPlayer.Character)
end

localPlayer.CharacterAdded:Connect(disableJump)
local function applyRoundState(payload)
	latestRoundState = if payload then payload.state else RoundStates.Waiting
	latestRemainingSeconds = if payload then payload.remainingSeconds or 0 else 0
	latestRoundReceivedAt = os.clock()

	if latestRoundState == RoundStates.Countdown then
		controlsDisabledUntil = os.clock() + latestRemainingSeconds
	elseif latestRoundState == RoundStates.Playing then
		controlsDisabledUntil = 0
		setControlsEnabled(true)
	end
end

local function applyLocalPlayerState(state)
	latestLocalState = state
end

RoundStateChanged.OnClientEvent:Connect(applyRoundState)

PlayerStateChanged.OnClientEvent:Connect(function(userId, state)
	if userId == localPlayer.UserId then
		applyLocalPlayerState(state)
	end
end)

GameSnapshot.OnClientEvent:Connect(function(snapshot)
	if not snapshot then
		return
	end

	if snapshot.round then
		applyRoundState(snapshot.round)
	end

	if snapshot.playerStates then
		applyLocalPlayerState(snapshot.playerStates[tostring(localPlayer.UserId)])
	end
end)

RunService.RenderStepped:Connect(function()
	local remainingSeconds = math.max(0, latestRemainingSeconds - (os.clock() - latestRoundReceivedAt))
	local isOutDuringRound = latestRoundState == RoundStates.Playing
		and latestLocalState ~= nil
		and latestLocalState.isAlive == false
	local shouldDisableControls = os.clock() < controlsDisabledUntil
		or isOutDuringRound
		or (latestRoundState == RoundStates.Countdown and remainingSeconds > 0)

	if shouldDisableControls and not controlsDisabledAt then
		setControlsEnabled(false)
	elseif not shouldDisableControls and controlsDisabledAt then
		setControlsEnabled(true)
	end

	if controlsDisabledAt and os.clock() - controlsDisabledAt > 6 then
		setControlsEnabled(true)
	end
end)

RunService:BindToRenderStep("BlastGridTopDownCamera", Enum.RenderPriority.Camera.Value + 1, updateCamera)
RequestGameSnapshot:FireServer()
