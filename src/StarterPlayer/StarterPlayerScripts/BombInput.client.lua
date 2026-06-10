local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GridGeometry = require(Shared:WaitForChild("GridGeometry"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RequestPlaceBomb = Remotes:WaitForChild("RequestPlaceBomb")

local localPlayer = Players.LocalPlayer
local inputDebounce = false

local function getRequestedBombCell()
	local character = localPlayer.Character
	if not character then
		return nil, nil
	end

	return GridGeometry.GetDominantGridCellFromBounds(GridGeometry.GetCharacterBounds(character))
end

local function requestPlaceBomb()
	if inputDebounce then
		return
	end

	inputDebounce = true

	local x, y = getRequestedBombCell()
	RequestPlaceBomb:FireServer(x, y)

	task.delay(0.15, function()
		inputDebounce = false
	end)
end

local function handlePlaceBomb(_actionName, inputState)
	if inputState == Enum.UserInputState.Begin then
		requestPlaceBomb()
	end

	return Enum.ContextActionResult.Sink
end

ContextActionService:BindAction(
	"PlaceBomb",
	handlePlaceBomb,
	false,
	Enum.KeyCode.F
)
