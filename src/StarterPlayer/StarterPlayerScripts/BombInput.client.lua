local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GridUtils = require(Shared:WaitForChild("GridUtils"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RequestPlaceBomb = Remotes:WaitForChild("RequestPlaceBomb")

local localPlayer = Players.LocalPlayer
local inputDebounce = false

local function getRequestedBombCell()
	local character = localPlayer.Character
	if not character then
		return nil, nil
	end

	local pivot, size = character:GetBoundingBox()
	local halfSize = size / 2
	local minX = pivot.Position.X - halfSize.X
	local maxX = pivot.Position.X + halfSize.X
	local minZ = pivot.Position.Z - halfSize.Z
	local maxZ = pivot.Position.Z + halfSize.Z
	local centerX, centerY = GridUtils.WorldToGrid(pivot.Position)
	local bestX = centerX
	local bestY = centerY
	local bestArea = -math.huge

	for y = centerY - 1, centerY + 1 do
		for x = centerX - 1, centerX + 1 do
			if GridUtils.IsInsideGrid(x, y) then
				local cellCenter = GridUtils.GridToWorld(x, y)
				local cellHalfSize = GridUtils.GridToWorld(x + 1, y).X - cellCenter.X
				cellHalfSize = math.abs(cellHalfSize) / 2
				local cellMinX = cellCenter.X - cellHalfSize
				local cellMaxX = cellCenter.X + cellHalfSize
				local cellMinZ = cellCenter.Z - cellHalfSize
				local cellMaxZ = cellCenter.Z + cellHalfSize
				local overlapX = math.max(0, math.min(maxX, cellMaxX) - math.max(minX, cellMinX))
				local overlapZ = math.max(0, math.min(maxZ, cellMaxZ) - math.max(minZ, cellMinZ))
				local area = overlapX * overlapZ

				if area > bestArea then
					bestArea = area
					bestX = x
					bestY = y
				end
			end
		end
	end

	return bestX, bestY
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
