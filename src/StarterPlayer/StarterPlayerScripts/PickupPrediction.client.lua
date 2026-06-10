local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local GridGeometry = require(Shared:WaitForChild("GridGeometry"))
local RoundStates = require(Shared:WaitForChild("RoundStates"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local PlayerStateChanged = Remotes:WaitForChild("PlayerStateChanged")
local RoundStateChanged = Remotes:WaitForChild("RoundStateChanged")
local RequestGameSnapshot = Remotes:WaitForChild("RequestGameSnapshot")
local GameSnapshot = Remotes:WaitForChild("GameSnapshot")

local localPlayer = Players.LocalPlayer
local latestRoundState = RoundStates.Waiting
local latestLocalState = nil
local predictedPickups = {}
local suppressedUntilOverlapClears = {}
local watchedFolders = {}

local PREDICTION_TIMEOUT_SECONDS = 0.45
local PREDICTION_UPDATE_INTERVAL_SECONDS = 0.05

local PICKUP_FOLDERS = {
	{
		name = "Powerups",
		boundsScale = GameConfig.Powerups.PickupBoundsScale,
		pickups = {},
	},
	{
		name = "Curses",
		boundsScale = GameConfig.Curses.PickupBoundsScale,
		pickups = {},
	},
}

local function isLocalPlayerAbleToPickup(): boolean
	return latestRoundState == RoundStates.Playing
		and latestLocalState ~= nil
		and latestLocalState.isAlive == true
end

local function getPickupBounds(pickup: Instance, boundsScale: number)
	local x = pickup:GetAttribute("GridX")
	local y = pickup:GetAttribute("GridY")

	if typeof(x) ~= "number" or typeof(y) ~= "number" then
		return nil
	end

	return GridGeometry.GetCellBounds(x, y, boundsScale)
end

local function collectBaseParts(root: Instance)
	local parts = {}

	if root:IsA("BasePart") then
		table.insert(parts, root)
	end

	for _, descendant in ipairs(root:GetDescendants()) do
		if descendant:IsA("BasePart") then
			table.insert(parts, descendant)
		end
	end

	return parts
end

local function hidePickupLocally(pickup: Instance)
	local parts = collectBaseParts(pickup)
	local previousTransparency = {}

	for _, part in ipairs(parts) do
		previousTransparency[part] = part.LocalTransparencyModifier
		part.LocalTransparencyModifier = 1
	end

	predictedPickups[pickup] = {
		pickup = pickup,
		parts = parts,
		previousTransparency = previousTransparency,
		expiresAt = os.clock() + PREDICTION_TIMEOUT_SECONDS,
	}
end

local function restorePickup(pickup: Instance, prediction)
	for _, part in ipairs(prediction.parts) do
		if part.Parent then
			part.LocalTransparencyModifier = prediction.previousTransparency[part] or 0
		end
	end

	predictedPickups[pickup] = nil
	suppressedUntilOverlapClears[pickup] = true
end

local function cleanupPickup(pickup: Instance)
	predictedPickups[pickup] = nil
	suppressedUntilOverlapClears[pickup] = nil
end

local function resetPredictions()
	for pickup, prediction in pairs(table.clone(predictedPickups)) do
		restorePickup(pickup, prediction)
	end

	table.clear(suppressedUntilOverlapClears)
end

local function unregisterPickup(folderConfig, pickup: Instance)
	folderConfig.pickups[pickup] = nil
	cleanupPickup(pickup)
end

local function watchPickupFolder(folderConfig, folder: Instance)
	if watchedFolders[folderConfig.name] == folder then
		return
	end

	watchedFolders[folderConfig.name] = folder
	table.clear(folderConfig.pickups)

	for _, pickup in ipairs(folder:GetChildren()) do
		folderConfig.pickups[pickup] = true
	end

	folder.ChildAdded:Connect(function(pickup)
		folderConfig.pickups[pickup] = true
	end)

	folder.ChildRemoved:Connect(function(pickup)
		unregisterPickup(folderConfig, pickup)
	end)
end

local function connectPickupFolders()
	for _, folderConfig in ipairs(PICKUP_FOLDERS) do
		local folder = Workspace:FindFirstChild(folderConfig.name)
		if folder then
			watchPickupFolder(folderConfig, folder)
		end
	end

	Workspace.ChildAdded:Connect(function(child)
		for _, folderConfig in ipairs(PICKUP_FOLDERS) do
			if child.Name == folderConfig.name then
				watchPickupFolder(folderConfig, child)
				break
			end
		end
	end)
end

local function updatePredictedPickups(playerBounds)
	local now = os.clock()

	for pickup, prediction in pairs(table.clone(predictedPickups)) do
		if prediction.pickup.Parent == nil then
			cleanupPickup(pickup)
		elseif now >= prediction.expiresAt then
			restorePickup(pickup, prediction)
		end
	end

	for pickup in pairs(table.clone(suppressedUntilOverlapClears)) do
		if pickup.Parent == nil then
			cleanupPickup(pickup)
		end
	end

	for _, folderConfig in ipairs(PICKUP_FOLDERS) do
		for pickup in pairs(folderConfig.pickups) do
			local pickupBounds = getPickupBounds(pickup, folderConfig.boundsScale)

			if pickupBounds then
				if suppressedUntilOverlapClears[pickup] then
					if not GridGeometry.BoundsOverlap(playerBounds, pickupBounds) then
						suppressedUntilOverlapClears[pickup] = nil
					end
				elseif not predictedPickups[pickup] and GridGeometry.BoundsOverlap(playerBounds, pickupBounds) then
					hidePickupLocally(pickup)
				end
			end
		end
	end
end

local function applyRoundState(payload)
	latestRoundState = if payload then payload.state or RoundStates.Waiting else RoundStates.Waiting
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

connectPickupFolders()

local predictionAccumulator = 0
RunService.Heartbeat:Connect(function(deltaTime)
	predictionAccumulator += deltaTime
	if predictionAccumulator < PREDICTION_UPDATE_INTERVAL_SECONDS then
		return
	end

	predictionAccumulator = 0

	if not isLocalPlayerAbleToPickup() then
		resetPredictions()
		return
	end

	local character = localPlayer.Character
	if not character then
		return
	end

	local playerBounds = GridGeometry.GetCharacterBounds(character)
	updatePredictedPickups(playerBounds)
end)

RequestGameSnapshot:FireServer()
