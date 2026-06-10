local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))

local StatsView = {}
StatsView.__index = StatsView

function StatsView.new(root: Instance, uiFactory)
	local self = setmetatable({}, StatsView)

	self._panel = uiFactory.createPanel(
		root,
		"StatsPanel",
		Vector2.new(0, 0),
		UDim2.new(0, 12, 0, 84),
		UDim2.new(0, 220, 0, 132)
	)
	uiFactory.createVerticalLayout(self._panel, 4)

	self._bombsLabel = uiFactory.createLabel("Bombs", self._panel, 15, false)
	self._fireLabel = uiFactory.createLabel("Fire", self._panel, 15, false)
	self._curseLabel = uiFactory.createLabel("Curse", self._panel, 15, false)
	self._aliveLabel = uiFactory.createLabel("Alive", self._panel, 15, false)

	return self
end

function StatsView:update(localState, localCurseReceivedAt: number?)
	if localState then
		local availableBombs = math.max(0, localState.maxBombs - localState.activeBombs)
		self._bombsLabel.Text = `Bombs: {availableBombs}/{localState.maxBombs}`
		self._fireLabel.Text = `Fire: {localState.firePower}`
		self._aliveLabel.Text = if localState.isAlive then "Status: alive" else "Status: out"

		if localState.currentCurse then
			local elapsed = if localCurseReceivedAt then os.clock() - localCurseReceivedAt else 0
			local remaining = math.max(0, GameConfig.Curses.DurationSeconds - elapsed)
			self._curseLabel.Text = `Curse: {localState.currentCurse} {math.ceil(remaining)}s`
		else
			self._curseLabel.Text = "Curse: none"
		end
	else
		self._bombsLabel.Text = "Bombs: -"
		self._fireLabel.Text = "Fire: -"
		self._curseLabel.Text = "Curse: none"
		self._aliveLabel.Text = "Status: -"
	end
end

return StatsView
