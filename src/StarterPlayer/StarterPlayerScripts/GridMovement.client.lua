local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CellTypes = require(Shared:WaitForChild("CellTypes"))
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local GridUtils = require(Shared:WaitForChild("GridUtils"))

local localPlayer = Players.LocalPlayer

local MOVE_ACTION = "GridMove"
local CENTERING_STRENGTH = 0.4
local CENTERING_DEAD_ZONE = 0.08

local inputState = {
	[Enum.KeyCode.W] = false,
	[Enum.KeyCode.A] = false,
	[Enum.KeyCode.S] = false,
	[Enum.KeyCode.D] = false,
}

local BLOCKING_CELLS = {
	[CellTypes.SolidWall] = true,
	[CellTypes.SoftBlock] = true,
	[CellTypes.Bomb] = true,
}

local function disableDefaultControls()
	local playerScripts = localPlayer:WaitForChild("PlayerScripts")
	local playerModule = playerScripts:WaitForChild("PlayerModule")
	local controls = require(playerModule):GetControls()
	controls:Disable()
end

local function getHumanoid()
	local character = localPlayer.Character
	if not character then
		return nil
	end

	return character:FindFirstChildOfClass("Humanoid")
end

local function getRootPart()
	local character = localPlayer.Character
	if not character then
		return nil
	end

	local rootPart = character:FindFirstChild("HumanoidRootPart")
	if rootPart and rootPart:IsA("BasePart") then
		return rootPart
	end

	return nil
end

local function getCellType(x: number, y: number): string?
	local arena = Workspace:FindFirstChild("Arena")
	if not arena then
		return nil
	end

	for _, part in ipairs(arena:GetChildren()) do
		if part:GetAttribute("GridX") == x and part:GetAttribute("GridY") == y then
			return part:GetAttribute("CellType")
		end
	end

	return nil
end

local function isBlocked(x: number, y: number): boolean
	if not GridUtils.IsInsideGrid(x, y) then
		return true
	end

	local cellType = getCellType(x, y)
	return BLOCKING_CELLS[cellType] == true
end

local function handleMoveInput(_actionName, inputStateValue, inputObject)
	if inputState[inputObject.KeyCode] == nil then
		return Enum.ContextActionResult.Pass
	end

	inputState[inputObject.KeyCode] = inputStateValue ~= Enum.UserInputState.End
	return Enum.ContextActionResult.Sink
end

local function getRawMoveVector(): Vector3
	local x = 0
	local z = 0

	if inputState[Enum.KeyCode.A] then
		x -= 1
	end
	if inputState[Enum.KeyCode.D] then
		x += 1
	end
	if inputState[Enum.KeyCode.W] then
		z -= 1
	end
	if inputState[Enum.KeyCode.S] then
		z += 1
	end

	return Vector3.new(x, 0, z)
end

local function addCentering(moveVector: Vector3, rootPosition: Vector3, lockX: boolean, lockZ: boolean): Vector3
	local gridX, gridY = GridUtils.WorldToGrid(rootPosition)
	local cellCenter = GridUtils.GridToWorld(gridX, gridY)
	local centeredMove = moveVector

	if lockX then
		local offset = cellCenter.X - rootPosition.X
		if math.abs(offset) > CENTERING_DEAD_ZONE then
			centeredMove += Vector3.new(math.clamp(offset * CENTERING_STRENGTH, -1, 1), 0, 0)
		end
	end

	if lockZ then
		local offset = cellCenter.Z - rootPosition.Z
		if math.abs(offset) > CENTERING_DEAD_ZONE then
			centeredMove += Vector3.new(0, 0, math.clamp(offset * CENTERING_STRENGTH, -1, 1))
		end
	end

	return centeredMove
end

local function filterMoveVector(moveVector: Vector3, rootPosition: Vector3): Vector3
	local gridX, gridY = GridUtils.WorldToGrid(rootPosition)
	local blockedUp = isBlocked(gridX, gridY - 1)
	local blockedDown = isBlocked(gridX, gridY + 1)
	local blockedLeft = isBlocked(gridX - 1, gridY)
	local blockedRight = isBlocked(gridX + 1, gridY)
	local filteredX = moveVector.X
	local filteredZ = moveVector.Z

	if filteredZ < 0 and blockedUp then
		filteredZ = 0
	elseif filteredZ > 0 and blockedDown then
		filteredZ = 0
	end

	if filteredX < 0 and blockedLeft then
		filteredX = 0
	elseif filteredX > 0 and blockedRight then
		filteredX = 0
	end

	if blockedUp and blockedDown then
		filteredZ = 0
	end

	if blockedLeft and blockedRight then
		filteredX = 0
	end

	return addCentering(Vector3.new(filteredX, 0, filteredZ), rootPosition, blockedLeft and blockedRight, blockedUp and blockedDown)
end

ContextActionService:BindActionAtPriority(
	MOVE_ACTION,
	handleMoveInput,
	false,
	Enum.ContextActionPriority.High.Value,
	Enum.KeyCode.W,
	Enum.KeyCode.A,
	Enum.KeyCode.S,
	Enum.KeyCode.D
)

task.spawn(disableDefaultControls)

RunService:BindToRenderStep("BlastGridMovement", Enum.RenderPriority.Input.Value + 1, function()
	local humanoid = getHumanoid()
	local rootPart = getRootPart()
	if not humanoid or not rootPart then
		return
	end

	local moveVector = filterMoveVector(getRawMoveVector(), rootPart.Position)
	if moveVector.Magnitude > 1 then
		moveVector = moveVector.Unit
	end

	humanoid:Move(moveVector, false)
end)
