local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CellTypes = require(Shared.CellTypes)
local GameConfig = require(Shared.GameConfig)
local GridGeometry = require(Shared.GridGeometry)
local GridUtils = require(Shared.GridUtils)

local ContactService = {}

ContactService._arenaService = nil
ContactService._playerStateService = nil
ContactService._roundService = nil
ContactService._curseService = nil
ContactService._lastCurseInfectionAt = {}

local function getCharacterBounds(player: Player)
	return GridGeometry.GetPlayerBounds(player)
end

local function killCharacter(player: Player)
	local character = player.Character
	if not character then
		return
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Health = 0
	end
end

function ContactService:Init(arenaService, playerStateService, roundService, curseService)
	self._arenaService = arenaService
	self._playerStateService = playerStateService
	self._roundService = roundService
	self._curseService = curseService
end

function ContactService:Start()
	task.spawn(function()
		while true do
			self:_updateFireContacts()
			self:_updateCurseInfections()
			task.wait(0.1)
		end
	end)
end

function ContactService:ClearAll()
	self._lastCurseInfectionAt = {}
end

function ContactService:_updateFireContacts()
	if not self._roundService:IsPlaying() then
		return
	end

	for _, player in ipairs(Players:GetPlayers()) do
		local state = self._playerStateService:GetState(player)
		local bounds = getCharacterBounds(player)

		if state and state.isAlive and bounds and self:_boundsTouchFire(bounds) then
			self._playerStateService:SetAlive(player, false)
			killCharacter(player)
		end
	end

	self._roundService:CheckWinCondition()
end

function ContactService:_boundsTouchFire(bounds): boolean
	local minGridX, minGridY = GridUtils.WorldToGrid(Vector3.new(bounds.minX, 0, bounds.minZ))
	local maxGridX, maxGridY = GridUtils.WorldToGrid(Vector3.new(bounds.maxX, 0, bounds.maxZ))

	for y = math.min(minGridY, maxGridY), math.max(minGridY, maxGridY) do
		for x = math.min(minGridX, maxGridX), math.max(minGridX, maxGridX) do
			local cell = self._arenaService:GetCell(x, y)
			if cell and cell.type == CellTypes.Fire and GridGeometry.BoundsOverlap(bounds, GridGeometry.GetFireBounds(x, y)) then
				return true
			end
		end
	end

	return false
end

function ContactService:_boundsTouchCellType(bounds, cellType: string): boolean
	local minGridX, minGridY = GridUtils.WorldToGrid(Vector3.new(bounds.minX, 0, bounds.minZ))
	local maxGridX, maxGridY = GridUtils.WorldToGrid(Vector3.new(bounds.maxX, 0, bounds.maxZ))

	for y = math.min(minGridY, maxGridY), math.max(minGridY, maxGridY) do
		for x = math.min(minGridX, maxGridX), math.max(minGridX, maxGridX) do
			local cell = self._arenaService:GetCell(x, y)
			if cell and cell.type == cellType then
				if GridGeometry.BoundsOverlapGridCell(bounds, x, y) then
					return true
				end
			end
		end
	end

	return false
end

function ContactService:_updateCurseInfections()
	if not self._roundService:IsPlaying() then
		return
	end

	local players = Players:GetPlayers()
	local now = os.clock()

	for _, sourcePlayer in ipairs(players) do
		local sourceState = self._playerStateService:GetState(sourcePlayer)
		if sourceState and sourceState.isAlive and sourceState.currentCurse then
			local sourceBounds = getCharacterBounds(sourcePlayer)
			if sourceBounds then
				for _, targetPlayer in ipairs(players) do
					if targetPlayer ~= sourcePlayer then
						self:_tryInfectPlayer(sourcePlayer, sourceState, sourceBounds, targetPlayer, now)
					end
				end
			end
		end
	end
end

function ContactService:_tryInfectPlayer(sourcePlayer: Player, sourceState, sourceBounds, targetPlayer: Player, now: number)
	local targetState = self._playerStateService:GetState(targetPlayer)
	if not targetState or not targetState.isAlive or targetState.currentCurse then
		return
	end

	local cooldownKey = `{sourcePlayer.UserId}:{targetPlayer.UserId}`
	local lastInfectionAt = self._lastCurseInfectionAt[cooldownKey] or 0
	if now - lastInfectionAt < GameConfig.Curses.InfectionCooldownSeconds then
		return
	end

	local targetBounds = getCharacterBounds(targetPlayer)
	if not targetBounds or not GridGeometry.BoundsOverlap(sourceBounds, targetBounds) then
		return
	end

	self._lastCurseInfectionAt[cooldownKey] = now
	self._curseService:ApplyCurse(targetPlayer, sourceState.currentCurse)
end

return ContactService
