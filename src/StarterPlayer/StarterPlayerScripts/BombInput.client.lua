local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RequestPlaceBomb = Remotes:WaitForChild("RequestPlaceBomb")

local PLACE_BOMB_KEYS = {
	[Enum.KeyCode.Space] = true,
	[Enum.KeyCode.F] = true,
}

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

UserInputService.InputBegan:Connect(function(input, gameProcessedEvent)
	if gameProcessedEvent then
		return
	end

	if PLACE_BOMB_KEYS[input.KeyCode] then
		requestPlaceBomb()
	end
end)
