local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local RoundStates = require(Shared:WaitForChild("RoundStates"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RoundStateChanged = Remotes:WaitForChild("RoundStateChanged")

local localPlayer = Players.LocalPlayer
local playerModule = require(localPlayer:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule"))
local controls = playerModule:GetControls()
local controlsDisabledAt = nil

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
RoundStateChanged.OnClientEvent:Connect(function(payload)
	setControlsEnabled(not payload or payload.state ~= RoundStates.Loading)
end)

RunService.RenderStepped:Connect(function()
	if controlsDisabledAt and os.clock() - controlsDisabledAt > 6 then
		setControlsEnabled(true)
	end
end)

RunService:BindToRenderStep("BlastGridTopDownCamera", Enum.RenderPriority.Camera.Value + 1, updateCamera)
