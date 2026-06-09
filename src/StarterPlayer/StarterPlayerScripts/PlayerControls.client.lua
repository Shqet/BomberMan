local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))

local localPlayer = Players.LocalPlayer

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

if localPlayer.Character then
	disableJump(localPlayer.Character)
end

localPlayer.CharacterAdded:Connect(disableJump)

RunService:BindToRenderStep("BlastGridTopDownCamera", Enum.RenderPriority.Camera.Value + 1, updateCamera)
