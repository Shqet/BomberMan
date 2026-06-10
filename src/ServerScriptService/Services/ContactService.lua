local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)

local ContactService = {}

ContactService._playerStateService = nil
ContactService._roundService = nil
ContactService._curseService = nil
ContactService._lastCurseInfectionAt = {}

local function getCharacterBounds(player: Player)
	local character = player.Character
	if not character then
		return nil
	end

	local pivot, size = character:GetBoundingBox()
	local halfSize = size / 2

	return {
		minX = pivot.Position.X - halfSize.X,
		maxX = pivot.Position.X + halfSize.X,
		minZ = pivot.Position.Z - halfSize.Z,
		maxZ = pivot.Position.Z + halfSize.Z,
	}
end

local function boundsOverlap(left, right): boolean
	return math.min(left.maxX, right.maxX) > math.max(left.minX, right.minX)
		and math.min(left.maxZ, right.maxZ) > math.max(left.minZ, right.minZ)
end

function ContactService:Init(playerStateService, roundService, curseService)
	self._playerStateService = playerStateService
	self._roundService = roundService
	self._curseService = curseService
end

function ContactService:Start()
	task.spawn(function()
		while true do
			self:_updateCurseInfections()
			task.wait(0.1)
		end
	end)
end

function ContactService:ClearAll()
	self._lastCurseInfectionAt = {}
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
	if not targetBounds or not boundsOverlap(sourceBounds, targetBounds) then
		return
	end

	self._lastCurseInfectionAt[cooldownKey] = now
	self._curseService:ApplyCurse(targetPlayer, sourceState.currentCurse)
end

return ContactService
