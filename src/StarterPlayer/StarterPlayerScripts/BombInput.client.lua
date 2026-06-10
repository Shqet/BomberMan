local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContextActionService = game:GetService("ContextActionService")

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RequestPlaceBomb = Remotes:WaitForChild("RequestPlaceBomb")

local inputDebounce = false

local function requestPlaceBomb()
	if inputDebounce then
		return
	end

	inputDebounce = true
	RequestPlaceBomb:FireServer()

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
